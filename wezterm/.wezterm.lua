-- Pull in the wezterm API
local wezterm = require 'wezterm'

-- This will hold the configuration.
local config = wezterm.config_builder()

-- This is where you actually apply your config choices

-- For example, changing the color scheme:
config.color_scheme = "Catppuccin Mocha" -- or Macchiato, Frappe, Latte, Macho, Mocha
-- config.color_scheme = '3024 (base16)'
-- config.color_scheme = 'midnight-in-mojave'

-- Windows only: start WSL by default and offer the Windows shells in the launcher.
-- On Linux and macOS WezTerm starts the login shell and uses the default launcher.
if wezterm.target_triple:find('windows') then
    config.default_prog = {"wsl.exe", "-d", "Ubuntu", "--cd", "~"}
    --config.default_prog = {"ubuntu.exe"}

    config.launch_menu = {
        {label="Ubuntu", args={'wsl.exe', '-d', 'Ubuntu', '--cd', '~'}},
        {label="openSUSE-Tumbleweed", args={'wsl.exe', '-d', 'openSUSE-Tumbleweed', '--cd', '~'}},
        {label="New pwsh", args={'pwsh.exe', '-NoLogo'}, cwd=wezterm.home_dir},
        {label="New cmd", args={'cmd.exe'}, cwd=wezterm.home_dir},
        {label="New PowerShell", args={'powershell.exe', '-NoLogo'}, cwd=wezterm.home_dir}
    }
end

-- and finally, return the configuration to wezterm
return config
