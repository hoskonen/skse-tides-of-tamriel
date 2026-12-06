-- Tides of Tamriel: SKSE helper plugin (FishingEnv) for the fishing overhaul.
set_xmakever("3.0.0")

-- include subprojects
includes("lib/commonlibsse-ng")

-- set project constants
set_project("TidesOfTamriel")
set_version("0.1.0")
set_license("GPL-3.0")
set_languages("c++23")
set_warnings("allextra")

-- add common rules
add_rules("mode.debug", "mode.releasedbg")
add_rules("plugin.vsxmake.autoupdate")

-- JSON for species profiles. Our own package: CommonLib's rex_json option stays off.
add_requires("nlohmann_json v3.12.0")

-- After every build the plugin is installed into the MO2 mod folder below
-- (<deploy_dir>/SKSE/Plugins). Override with --deploy_dir=..., or disable with
-- --deploy=n to install into build/deploy instead.
-- This replaces CommonLib's default of $XSE_TES5_MODS_PATH/<target name>.
option("deploy", function()
    set_default(true)
    set_showmenu(true)
    set_description("Install the built plugin into deploy_dir after building")
end)

option("deploy_dir", function()
    set_default([=[F:\Modding\Skyrim\Ancestries\mods\Tides Of Tamriel [SKSE]]=])
    set_showmenu(true)
    set_description("MO2 mod folder the plugin is installed into")
end)

-- define targets
target("TidesOfTamriel")
    set_kind("shared")
    -- decode generated Windows resource strings as UTF-8
    add_mrcflags("/c65001", { force = true })

    add_rules("commonlibsse-ng.plugin", {
        name = "TidesOfTamriel",
        author = "hoskonen",
        description = "Tides of Tamriel - fishing overhaul environment helper (FishingEnv)"
    })

    add_options("deploy", "deploy_dir")
    add_packages("nlohmann_json")

    -- ship the mod's data files (species profiles) with the DLL
    add_installfiles("data/(SKSE/**.json)")

    -- add src files
    add_files("src/**.cpp")
    add_headerfiles("src/**.h")
    add_includedirs("src")
    -- SKSE Menu Framework API (MIT, vendored from QTR-Modding/SKSE-Menu-Framework-3-Example).
    -- Header-only: it finds the framework's DLL at run time, so the menu is optional.
    add_includedirs("extern/SKSEMenuFramework")
    set_pcxxheader("src/pch.h")

    on_config(function(target)
        if has_config("deploy") and get_config("deploy_dir") then
            target:set("installdir", get_config("deploy_dir"))
        else
            target:set("installdir", path.join(os.projectdir(), get_config("builddir") or "build", "deploy", target:name()))
        end
    end)
