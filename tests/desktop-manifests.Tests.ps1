#Requires -Version 5.1
#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.2.0' }

Describe 'Desktop app manifest integration' {
    BeforeAll {
        $scoopHome = $env:SCOOP_HOME
        if (!$scoopHome) { $scoopHome = (Resolve-Path (scoop prefix scoop)).Path }
        . "$scoopHome\lib\core.ps1"
        . "$scoopHome\lib\json.ps1"
        . "$scoopHome\lib\versions.ps1"
        . "$scoopHome\lib\manifest.ps1"
        . "$scoopHome\lib\autoupdate.ps1"
        . "$scoopHome\lib\install.ps1"

        function Read-BucketManifest([string] $Name) {
            Get-Content -LiteralPath (Join-Path $PSScriptRoot "..\bucket\$Name.json") -Raw | ConvertFrom-Json
        }

        function get_hash_for_app {
            param($AppName, $Config, $Version, $URL, $Substitutions)
            if ($AppName -eq 'zapfast' -and $Config.url -ne '$baseurl/checksums.txt') {
                throw 'ZapFast should use the upstream checksum list.'
            }
            if ($URL -like '*aarch64*') { return ('b' * 64) }
            return ('a' * 64)
        }

        function Update-ManifestFixture([string] $Name) {
            $path = Join-Path $TestDrive "$Name.json"
            $manifest = Read-BucketManifest $Name
            Invoke-AutoUpdate -AppName $Name -Path $path -Manifest $manifest -Version '9.9.9' -CustomMatches @{}
            Get-Content -LiteralPath $path -Raw | ConvertFrom-Json
        }

        function Invoke-ZapFastInstallHook([string] $AppData, [string] $Root, [string] $Package, [switch] $GlobalInstall) {
            $previousAppData = $env:APPDATA
            $env:APPDATA = $AppData
            $scoopdir = $Root
            $globaldir = Join-Path $Root 'global'
            $dir = $Package
            $global = [bool]$GlobalInstall
            try {
                Invoke-HookScript -HookType pre_install -Manifest (Read-BucketManifest 'zapfast') -ProcessorArchitecture 64bit
            } finally {
                $env:APPDATA = $previousAppData
            }
        }
    }

    It 'updates both ZapFast architectures with their matching archive roots and hashes' {
        $manifest = Update-ManifestFixture 'zapfast'
        $manifest.version | Should -Be '9.9.9'
        foreach ($case in @(
            @{ Architecture = '64bit'; Target = 'x86_64'; Hash = 'a' * 64 },
            @{ Architecture = 'arm64'; Target = 'aarch64'; Hash = 'b' * 64 }
        )) {
            $asset = "zapfast-v9.9.9-$($case.Target)-pc-windows-msvc"
            $arch = $manifest.architecture.($case.Architecture)
            $arch.url | Should -Be "https://github.com/crmne/zapfast/releases/download/v9.9.9/$asset.zip"
            $arch.extract_dir | Should -Be $asset
            $arch.hash | Should -Be $case.Hash
        }
        ($manifest.pre_install -join "`n") | Should -Be ((Read-BucketManifest 'zapfast').pre_install -join "`n")
        $manifest.bin | Should -Be 'zapfast.exe'
        $manifest.shortcuts[0][0] | Should -Be 'zapfast.exe'
    }

    It 'updates the SideQuest Windows ZIP without adding an extraction directory' {
        $manifest = Update-ManifestFixture 'sidequest'
        $manifest.version | Should -Be '9.9.9'
        $manifest.architecture.'64bit'.url | Should -Be 'https://github.com/SideQuestVR/SideQuest/releases/download/v9.9.9/SideQuest-9.9.9-x64-win.zip'
        $manifest.architecture.'64bit'.hash | Should -Be ('a' * 64)
        $manifest.extract_dir | Should -BeNullOrEmpty
        $manifest.architecture.'64bit'.extract_dir | Should -BeNullOrEmpty
        $manifest.shortcuts[0][0] | Should -Be 'SideQuest.exe'
    }

    Context 'DS5 Bridge companion' {
        BeforeEach {
            $dir = Join-Path $TestDrive ('DS5 package ' + [guid]::NewGuid().ToString('N'))
            $wrapper = Join-Path $dir 'DS5 Bridge-win32-x64-2027-01-02T03-04-05-678Z'
            [void][IO.Directory]::CreateDirectory((Join-Path $wrapper 'resources'))
            [IO.File]::WriteAllText((Join-Path $wrapper 'DS5 Bridge.exe'), 'executable fixture')
            $manifest = Read-BucketManifest 'ds5-bridge'
        }

        It 'moves a timestamped wrapper intact so the Start menu target resolves' {
            Invoke-HookScript -HookType pre_install -Manifest $manifest -ProcessorArchitecture 64bit
            $wrapper | Should -Not -Exist
            (Join-Path $dir $manifest.shortcuts[0][0]) | Should -Exist
            (Join-Path $dir 'app\resources') | Should -Exist
        }

        It 'fails without moving files when two wrappers are present' {
            $second = Join-Path $dir 'DS5 Bridge-win32-x64-2027-01-03T03-04-05-678Z'
            [void][IO.Directory]::CreateDirectory($second)
            { Invoke-HookScript -HookType pre_install -Manifest $manifest -ProcessorArchitecture 64bit } |
                Should -Throw '*Expected one DS5 Bridge portable directory*'
            $wrapper | Should -Exist
            $second | Should -Exist
            (Join-Path $dir 'app') | Should -Not -Exist
        }

        It 'fails before normalizing a wrapper missing its executable' {
            Remove-Item -LiteralPath (Join-Path $wrapper 'DS5 Bridge.exe')
            { Invoke-HookScript -HookType pre_install -Manifest $manifest -ProcessorArchitecture 64bit } |
                Should -Throw '*missing the expected executable or resources*'
            $wrapper | Should -Exist
        }

        It 'fails without replacing an existing destination' {
            $destination = Join-Path $dir 'app'
            [void][IO.Directory]::CreateDirectory($destination)
            { Invoke-HookScript -HookType pre_install -Manifest $manifest -ProcessorArchitecture 64bit } | Should -Throw
            $wrapper | Should -Exist
            $destination | Should -Exist
        }

        It 'updates the x64 companion ZIP while preserving the launcher and architecture guard' {
            $updated = Update-ManifestFixture 'ds5-bridge'
            $updated.version | Should -Be '9.9.9'
            $updated.architecture.'64bit'.url | Should -Be 'https://github.com/SundayMoments/DS5_Bridge/releases/download/v9.9.9/DS5-Bridge-Companion-Portable-v9.9.9-win32-x64.zip'
            $updated.architecture.'64bit'.hash | Should -Be ('a' * 64)
            ($updated.pre_install -join "`n") | Should -Be ($manifest.pre_install -join "`n")
            $updated.shortcuts[0][0] | Should -Be 'app\DS5 Bridge.exe'
            foreach ($candidate in @($manifest, $updated)) {
                Get-SupportedArchitecture $candidate '64bit' | Should -Be '64bit'
                Get-SupportedArchitecture $candidate '32bit' | Should -BeNullOrEmpty
                Get-SupportedArchitecture $candidate 'arm64' | Should -BeNullOrEmpty
            }
        }
    }

    Context 'ZapFast pre-install hook' {
        BeforeEach {
            $root = Join-Path $TestDrive ([guid]::NewGuid().ToString('N') + ' scoop root')
            $package = Join-Path $root 'apps\zapfast\9.9.9'
            $appData = Join-Path $root 'app data'
            $config = Join-Path $appData 'paolino\zapfast\config'
            $settings = Join-Path $config 'settings.json'
            $marker = Join-Path $package 'zapfast-portable.txt'
            [void][IO.Directory]::CreateDirectory($package)
            [IO.File]::WriteAllText($marker, '')
        }

        It 'seeds a minimal BOM-free settings file on a fresh install' {
            Invoke-ZapFastInstallHook $appData $root $package
            $marker | Should -Not -Exist
            [Convert]::ToBase64String([IO.File]::ReadAllBytes($settings)) |
                Should -Be ([Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('{"check_for_updates": false}')))
        }

        It 'preserves explicit settings byte for byte' {
            [void][IO.Directory]::CreateDirectory($config)
            $original = '{"check_for_updates": true, "theme": "dark"}'
            [IO.File]::WriteAllText($settings, $original)
            Invoke-ZapFastInstallHook $appData $root $package
            [IO.File]::ReadAllText($settings) | Should -BeExactly $original
            $marker | Should -Not -Exist
        }

        It 'does not create settings in an existing config directory' {
            [void][IO.Directory]::CreateDirectory($config)
            Invoke-ZapFastInstallHook $appData $root $package
            $settings | Should -Not -Exist
        }

        It 'leaves room for <Legacy> config migration' -ForEach @(
            @{ Legacy = 'fastsapp' },
            @{ Legacy = 'fastwhatsapp' }
        ) {
            $legacyConfig = Join-Path $appData "paolino\$Legacy\config"
            [void][IO.Directory]::CreateDirectory($legacyConfig)
            Invoke-ZapFastInstallHook $appData $root $package
            $config | Should -Not -Exist
            $legacyConfig | Should -Exist
        }

        It 'skips an upgrade even when the app has never created config' {
            $installedVersion = Join-Path $root 'apps\zapfast\0.22.1'
            [void][IO.Directory]::CreateDirectory($installedVersion)
            [IO.File]::WriteAllText((Join-Path $installedVersion 'scoop-install.json'), '{}')
            Invoke-ZapFastInstallHook $appData $root $package
            $config | Should -Not -Exist
            $marker | Should -Not -Exist
        }

        It 'does not seed the installing user profile during a global install' {
            Invoke-ZapFastInstallHook $appData $root $package -GlobalInstall
            $config | Should -Not -Exist
            $marker | Should -Not -Exist
        }

        It 'warns and continues if the configuration cannot be created' {
            [void][IO.Directory]::CreateDirectory($appData)
            [IO.File]::WriteAllText((Join-Path $appData 'paolino'), 'existing file')
            $warnings = @(Invoke-ZapFastInstallHook $appData $root $package 3>&1)
            ($warnings -join "`n") | Should -Match 'Could not set the initial ZapFast update preference'
            $marker | Should -Not -Exist
        }
    }
}
