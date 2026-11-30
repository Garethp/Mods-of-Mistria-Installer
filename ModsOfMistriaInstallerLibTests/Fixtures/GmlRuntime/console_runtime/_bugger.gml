// A stand-in for the game's debug console, so the console bridge can be tested
// off-engine. It mirrors the surface mmapi_console.gml touches in
// Debug/Bugger.gml. That is the fluent BuggerCommand and BuggerArgument builders, the
// commands Map, add_command, execute_command with the game's parsing rules
// (space-separated tokens, "quoted strings" kept whole, the first argument
// selecting a subcommand, `help` printing the help, positional argument mapping
// with optional defaults), the cli with post and echo, and the input node's
// set_takes_input. Lines posted to the cli are kept in an array the bodies
// inspect. This chunk goes ahead of the prelude, like the modsave stub.

// The runner constant the bridge reads once. Bare identifiers resolve through
// the global scope on the pinned VM, so a global of the same name stands in.
global.DEBUG_TOOLS = true;

// The world the host checks before it builds (the player object and the
// room), the save's stats whose menu counter the build must leave as it found
// it, the anchor the host marks, and two switches that make the game's
// builder or the console's update throw. None of these names exists on the
// probe VM, and a bare name it cannot resolve throws, so obj_ari is a global.
global.obj_ari = 1;
global.__test_world_up = true;
global.__test_room = "world";
function instance_exists(obj) { return global.__test_world_up == true; }
function room() { return global.__test_room; }
function is_world_room(current) { return current != "menu"; }
global.__game_stats = { menu_opens: { bugger: 0 } };
global.__anchor = {};
global.__test_bugger_init_throws = false;
global.__test_bugger_update_throws = false;

// The engine's pause surface. The flag is a macro over a global and its bits
// are an enum, as they are in the game, so each reads the same whatever
// `self` is, a console command's struct included.
#macro PAUSE_STATUS global.__pause_status
global.__pause_status = 0;
enum PauseStatus {
    EMPTY = 0,
    CUTSCENE = 1,
    WINDOW = 2,
    MENU = 4,
}
function set_flag(flags, flag) { return flags | flag; }
function remove_flag(flags, flag) { return flags & ~flag; }

// The path resolver splits on dots. Not in the probe VM's stdlib.
function string_split(text, delim) {
    var parts = [];
    var current = "";
    var dl = string_length(delim);
    var len = string_length(text);
    var i = 1;
    while (i <= len) {
        if (dl > 0 && string_copy(text, i, dl) == delim) {
            array_push(parts, current);
            current = "";
            i += dl;
            continue;
        }
        current += string_char_at(text, i);
        i += 1;
    }
    array_push(parts, current);
    return parts;
}

// Text measurement, six pixels per character, so a wrap width is predictable.
function string_width_font(text, font) {
    return string_length(text) * 6;
}

// ── Map and List, the engine's data structures the console uses ────────────

function __test_map() constructor {
    self.store = {};
    function insert(key, value) { self.store[$ key] = value; }
    function get(key) { return self.store[$ key]; }
    function contains_key(key) { return self.store[$ key] != undefined; }
    function keys() { return struct_get_names(self.store); }
}

function __test_list() constructor {
    self.items = [];
    function push(value) { array_push(self.items, value); }
    function count() { return array_length(self.items); }
    function get(index) { return self.items[index]; }
    function is_empty() { return array_length(self.items) == 0; }
}

// ── The builders ───────────────────────────────────────────────────────────

function BuggerArgument(name) {
    return new __test_bugger_argument(name);
}

// The game's argument keeps its optional flag in a field named like its
// optional() method, and the method wins that name, which is why the game's
// parser never refuses a missing argument. The stand-in keeps the flag under
// is_optional for inspection, and its parser mirrors the game by not reading it.
function __test_bugger_argument(name) constructor {
    self.name = name;
    self.help_text = undefined;
    self.is_optional = false;
    self.values = undefined;
    self.default_value = undefined;
    function help(text) { self.help_text = text; return self; }
    function optional(default_value) { self.is_optional = true; self.default_value = default_value; return self; }
    function values(list) { self.values = list; return self; }
}

function BuggerCommand(name) {
    return new __test_bugger_command(name);
}

function __test_bugger_command(name) constructor {
    self.name = name;
    self.help_text = undefined;
    self.author_name = undefined;
    self.args = new __test_list();
    self.subcommands = new __test_map();
    self.my_process = function(args) {};
    function help(text) { self.help_text = text; return self; }
    function author(text) { self.author_name = text; return self; }
    function arg(spec) { self.args.push(spec); return self; }
    function subcommand(command) { self.subcommands.insert(command.name, command); return self; }
    function process(fn) { self.my_process = fn; return self; }
    function display_help_message() { global.__bugger.cli.post("help: " + self.name); }
}

// ── The cli ────────────────────────────────────────────────────────────────

function __test_bugger_canvas() constructor {
    self.enabled = false;
    function get_enabled() { return self.enabled; }
    function enable() { self.enabled = true; }
    function disable() { self.enabled = false; }
}

function __test_bugger_input() constructor {
    self.takes_input = false;
    self.releases = 0;
    function set_takes_input(flag) {
        self.takes_input = flag;
        if (flag == false) { self.releases += 1; }
        return self;
    }
    function get_takes_input() { return self.takes_input; }
}

// The console's window and log node, as far as the bridge measures them. That
// is the window's width and the log's font. string_width_font is stubbed above
// at six pixels per character, so a width of 2000 holds 330 characters and the
// bodies narrow it on purpose when they test wrapping.
function __test_bugger_window() constructor {
    self.width = 2000;
    function get_width() { return self.width; }
}

function __test_bugger_log() constructor {
    function get_font() { return "test_font"; }
}

function __test_bugger_cli() constructor {
    self.lines = [];
    self.canvas = new __test_bugger_canvas();
    self.cli_input = new __test_bugger_input();
    self.window = new __test_bugger_window();
    self.cli_log = new __test_bugger_log();
    function post(text) { array_push(self.lines, string(text)); }
    // The game's echo formats its arguments and then calls self.post, so a
    // post the bridge replaced is reached from inside the menu's own method.
    function echo(text) { self.post(string(text)); }
    function show() { self.canvas.enable(); }
    function hide() { self.canvas.disable(); }
}

// ── The console ────────────────────────────────────────────────────────────

function __test_bugger_tokens(source) {
    var tokens = [];
    var current = "";
    var in_quotes = false;
    var have = false;
    var len = string_length(source);
    for (var i = 1; i <= len; i++) {
        var ch = string_char_at(source, i);
        if (ch == "\"") {
            in_quotes = (in_quotes == false);
            have = true;
            continue;
        }
        if (ch == " " && in_quotes == false) {
            if (have) {
                array_push(tokens, current);
                current = "";
                have = false;
            }
            continue;
        }
        current += ch;
        have = true;
    }
    if (have) { array_push(tokens, current); }
    return tokens;
}

function Bugger() constructor {
    self.cli = new __test_bugger_cli();
    self.commands = new __test_map();
    self.hide_ui = false;
    self.updates = 0;

    // The game's constructor spawns its menu through ANCHOR.spawn_menu, which
    // counts the open in GAME_STATS.menu_opens. Mirrored, so the host's restore
    // of that counter is tested.
    var stats = global[$ "__game_stats"];
    if (stats != undefined) { stats.menu_opens.bugger += 1; }

    function add_command(command) {
        self.commands.insert(command.name, command);
        return self;
    }

    function update() {
        if (global.__test_bugger_update_throws) { throw "update boom"; }
        self.updates += 1;
    }

    function parse_command(source) {
        var tokens = __test_bugger_tokens(source);
        if (array_length(tokens) == 0) { return undefined; }
        var command = self.commands.get(tokens[0]);
        if (command == undefined) {
            self.cli.post("Unrecognized command: " + tokens[0]);
            return undefined;
        }
        var user_arguments = [];
        for (var i = 1; i < array_length(tokens); i++) { array_push(user_arguments, tokens[i]); }
        if (array_length(user_arguments) > 0 && command.subcommands.contains_key(user_arguments[0])) {
            command = command.subcommands.get(user_arguments[0]);
            array_delete(user_arguments, 0, 1);
        }
        var help_request = array_length(user_arguments) > 0 && user_arguments[0] == "help";
        // The game's parser means to refuse a missing required argument, but its
        // optional flag shares a name with the optional() method and always reads
        // as set, so every missing argument arrives as the default, undefined for
        // a required one. Mirrored here.
        var args = {};
        for (var j = 0; j < command.args.count(); j++) {
            var arg = command.args.get(j);
            if (j >= array_length(user_arguments)) {
                args[$ arg.name] = arg.default_value;
                continue;
            }
            args[$ arg.name] = user_arguments[j];
        }
        return { command: command, args: args, help_request: help_request };
    }

    function execute_command(source) {
        try {
            var info = self.parse_command(source);
            if (info == undefined) { return; }
            if (info.help_request) {
                info.command.display_help_message();
                return;
            }
            info.command.my_process(info.args);
        } catch (err) {
            self.cli.echo("error: " + string(err));
        }
    }
}

// The game's command builder, which its file declares after a flag check the
// pinned VM hoists past. The stand-in installs a few of the game's own names.
function bugger_initialize() {
    if (global.__test_bugger_init_throws) { throw "init boom"; }
    global.__bugger.add_command(BuggerCommand("help").help("the game's own").process(function(args) {
        global.__bugger.cli.post("Here is a list of available commands:");
    }));
    global.__bugger.add_command(BuggerCommand("npc").help("the game's own").process(function(args) {}));
    global.__bugger.add_command(BuggerCommand("anchor").help("the game's own").process(function(args) {}));
}

// ── Helpers for the bodies ─────────────────────────────────────────────────

function test_console_reset() {
    global.__bugger = new Bugger();
}

function test_console_clear() {
    global.__bugger.cli.lines = [];
}

function test_console_find(needle) {
    var lines = global.__bugger.cli.lines;
    for (var i = 0; i < array_length(lines); i++) {
        if (string_pos(needle, lines[i]) > 0) { return true; }
    }
    return false;
}
