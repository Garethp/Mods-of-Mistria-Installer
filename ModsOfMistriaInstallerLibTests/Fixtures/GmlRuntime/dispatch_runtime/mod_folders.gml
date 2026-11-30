// Whose code a script folder holds. Whether a folder is a mod's goes by the
// list the installer wrote, which comes from a file of its own. Asked ahead of
// that file, no folder is a mod's, and the list is read once it is there.

mmapi_log_set_sinks(false, true);

global.__mmapi_mod_folder_set = undefined;
global.__mmapi_mod_folders = undefined;
deq("with no list of mod folders yet, no folder is a mod's", __mmapi_is_mod_folder("someauthor_warp_kit"), false);
global.__mmapi_mod_folders = ["someauthor_warp_kit"];
deq("once the list is there, its folders are mods'", __mmapi_is_mod_folder("someauthor_warp_kit"), true);
deq("  and no other folder is", __mmapi_is_mod_folder("elsewhere"), false);

// The mod whose code called the framework is the one that declared from the
// caller's script folder. The probe VM runs one file, which has no script
// folder to read, so the current mod stands in.
mmapi_mod_declare("mf_caller_mod", "1");
deq("with no folder to go by, the caller's mod is the current one", __mmapi_caller_mod(), "mf_caller_mod");
