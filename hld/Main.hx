package hld;

#if debug
@:jsRequire('source-map-support')
extern class SMS {
	public static function install() : Void;
}
class SMSInstall {
	static function __init__() : Void {
		SMS.install();
	}
}
#end

/**
	Commandline interface - GDB like
**/
class Main {

	var args = Sys.args();
	var debugPort = 5001;
	var file = null;
	var pid : Null<Int>;
	var breaks = [];
	var dbg : hld.Debugger;
	var stdin = Sys.stdin();
	var isCi = false;
	var optimizeDebug = false;
	var hotReload = false;

	#if nodejs
	var process : js.node.child_process.ChildProcess;
	#else
	var process : sys.io.Process;
	#end

	function new() {
	}

	function error( msg ) {
		Sys.stderr().writeString(msg + "\n");
		Sys.exit(1);
	}

	function init() {
		var cmd = "hl";
		while( args.length > 0 && args[0].charCodeAt(0) == '-'.code ) {
			var param = args.shift();
			switch( param ) {
			case "-port":
				param = args.shift();
				if( param == null || (debugPort = Std.parseInt(param)) == 0 )
					error("Require port int value");
			case "-attach":
				param = args.shift();
				if( param == null || (pid = Std.parseInt(param)) == null )
					error("Require attach process id value");
			case "--cmd":
				cmd = args.shift();
			case "--cwd":
				Sys.setCwd(args.shift());
			case "--input":
				var file = args.shift();
				var inputArgs = ~/[\n\r\t]+/g.split(StringTools.trim(sys.io.File.getContent(file)));
				while( inputArgs.length > 0 ) {
					var a = inputArgs.pop();
					if( StringTools.endsWith(a,'"') ) {
						if( StringTools.startsWith(a,'"') ) {
							args.unshift(a.substr(1,a.length-2));
							continue;
						}
						var arg = [a.substr(0,a.length-1)];
						while( true ) {
							var a = inputArgs.pop();
							if( a == null ) break;
							if( StringTools.startsWith(a,'"') ) {
								arg.unshift(a.substr(1));
								break;
							}
							arg.unshift(a);
						}
						args.unshift(arg.join(" "));
						continue;
					}
					args.unshift(a);
				}
			case "--ci":
				isCi = true;
			case "--debug-opt":
				optimizeDebug = true;
			case "--hot-reload":
				hotReload = true;
			case "--debug":
				Debugger.DEBUG = true;
			default:
				error("Unsupported parameter " + param);
			}
		}
		file = args.shift();
		if( file == null ) {
			Sys.println("hldebug [-port <port>] [--cwd <path>] [--debug-opt] [--hot-reload] <file.hl> [<commands>]");
			Sys.exit(1);
		}
		if( !sys.FileSystem.exists(file) )
			error(file+" not found");

		var hlArgs = [];
		if( args[0] == "--args" ) {
			args.shift();
			while( true ) {
				var a = args.shift();
				if( a == null || a == "--" ) break;
				hlArgs.push(a);
			}
		}

		dbg = new hld.Debugger();
		dbg.loadModule(sys.io.File.getBytes(file));
		dbg.watchFile(file);

		if( pid == null ) {
			var args = ["--debug", "" + debugPort, "--debug-wait"];
			if( optimizeDebug ) args.push("--debug-opt");
			if( hotReload ) args.push("--hot-reload");
			args = args.concat([file]).concat(hlArgs);
			#if nodejs
			process = js.node.ChildProcess.spawn(cmd, args);
			process.stdout.on("data", function(data:String) Sys.print(data));
			process.stderr.on("data", function(data:String) Sys.stderr().writeString(data));
			pid = process.pid;
			#else
			process = new sys.io.Process(cmd, args);
			pid = process.getPid();
			#end
		}

		function getAPI() : hld.Api {
			#if hl
			return new hld.HLDebugApi(pid, dbg.is64);
			#elseif nodejs
			return new hld.NodeDebugApiNative(pid, dbg.is64);
			#else
			throw "This platform does not have a debug API";
			return null;
			#end
		}

		var connectStart = haxe.Timer.stamp();
		dbg.connectTries("127.0.0.1", debugPort, 10, function(b) {
			if( !b || !dbg.init(getAPI()) ) {
				dumpProcessOut();
				error("Failed to access process #" + pid + " on port " + debugPort + " for debugging");
				return;
			}
			if( Debugger.DEBUG )
				Sys.println("Connected in " + Std.int((haxe.Timer.stamp() - connectStart) * 100) / 100 + "s");
			while( command() ) {
			}
			Sys.exit(0);
		});
	}

	function frameStr( f : Debugger.StackInfo, ?debug ) {
		if( f == null ) return "???";
		if( f.file == Debugger.NATIVE_FRAME ) return f.file;
		return f.file+":" + f.line + (f.context == null ? "" : " ("+f.context.obj.name+"::"+f.context.field+")") + (debug ? " @"+f.ebp.toString():"");
	}

	function dumpProcessOut() {
		if( process == null ) return;
		#if nodejs
		process.kill("SIGKILL");
		#else
		if( process.exitCode(false) == null ) process.kill();
		Sys.print(process.stdout.readAll().toString());
		Sys.stderr().writeString(process.stderr.readAll().toString());
		#end
	}

	function clearBP() {
		var count = breaks.length;
		for( b in breaks )
			dbg.removeBreakpoint(b.file, b.line);
		breaks = [];
		Sys.println(count + " breakpoints removed");
	}

	function handleResult( r : hld.Api.WaitResult ) {
		switch( r ) {
		case Exit:
			#if !nodejs
			dbg.resume();
			#end
			Sys.println("Process has exit");
			Sys.exit(0);
		case Breakpoint:
			var threadName = if( isCi ) "Thread" else dbg.getThreadName(dbg.stoppedThread);
			Sys.println(threadName + " paused " + frameStr(dbg.getStackFrame()));
			var exc = dbg.getExceptionText();
			if( exc != null )
				Sys.println("Exception: "+exc);
		case Error:
			Sys.println("*** an error has occurred, paused ***");
		case Watchbreak:
			var w = dbg.watchBreak;
			Sys.println("Watch change " + (isCi ? "" : w.ptr.toString() + ":") + dbg.eval.typeStr(w.t) + " = " + dbg.eval.valueStr(dbg.eval.fetch(w)) + " at "+frameStr(dbg.getStackFrame()));
		case Timeout:
			handleResult(dbg.pause());
		case StackOverflow:
			Sys.println("*** stack overflow, paused ***");
		default:
			throw "assert "+r;
		}
	}

	function command() {
		#if !nodejs
		if( process != null ) {
			var ecode = process.exitCode(false);
			if( ecode != null ) {
				dumpProcessOut();
				error("Process exit with code " + ecode);
			}
		}
		#end

		Sys.print("> ");
		var r = args.shift();
		if( r == null )
			r = stdin.readLine();
		else
			Sys.println(r);
		var args = ~/[ \t\r\n]+/g.split(r);
		var cmd = args.shift();
		inline function nextArg() {
			var a = args.shift();
			if( a == null ) throw cmd+" is mising argument";
			return a;
		}
		switch( cmd ) {
		case "q", "quit":
			if( !isCi )
				dumpProcessOut();
			else if( process != null )
				process.kill(#if nodejs "SIGKILL" #end);
			return false;
		case "r", "run", "c", "continue":
			var time = args.shift();
			var end = time == null ? null : Sys.time() + Std.parseFloat(time);
			while( true ) {
				var r = dbg.run(end == null ? null : Math.max(0, end - Sys.time()));
				if( r == Handled && end != null && Sys.time() >= end )
					r = dbg.stoppedThread == null ? Timeout : Breakpoint;
				if( r == Handled ) continue;
				handleResult(r);
				break;
			}
		case "bt", "backtrace":
			for( f in dbg.getBackTrace() )
				Sys.println(frameStr(f));
		case "btdebug":
			for( f in dbg.getBackTrace() )
				Sys.println(frameStr(f,true));
		case "where":
			Sys.println(frameStr(dbg.getStackFrame()));
		case "frame","f":
			if( args.length == 1 )
				dbg.currentStackFrame = Std.parseInt(args[0]);
			Sys.println(frameStr(dbg.getStackFrame()));
		case "up":
			dbg.currentStackFrame += args.length == 0 ? 1 : Std.parseInt(args[0]);
			if( dbg.currentStackFrame >= dbg.stackFrameCount )
				dbg.currentStackFrame = dbg.stackFrameCount - 1;
			Sys.println(frameStr(dbg.getStackFrame()));
		case "down":
			dbg.currentStackFrame -= args.length == 0 ? 1 : Std.parseInt(args[0]);
			if( dbg.currentStackFrame < 0 )
				dbg.currentStackFrame = 0;
			Sys.println(frameStr(dbg.getStackFrame()));
		case "b", "break":
			var fileLine = nextArg().split(":");
			var line = Std.parseInt(fileLine.pop());
			var file = fileLine.join(":");
			var condition = args.shift();
			line = dbg.addBreakpoint(file, line, condition);
			if( line >= 0 ) {
				breaks.push({file:file, line:line, condition:condition});
				Sys.println("Breakpoint set line " + line + (condition == null ? "" : ", cond: " + condition));
			} else
				Sys.println("No breakpoint set");
		case "p", "print", "global":
			var expr = nextArg();
			if( expr == null ) {
				Sys.println("Requires expression");
				return true;
			}
			var global = cmd == "global";
			var v = if( Debugger.DEBUG ) dbg.getValue(expr, global) else try dbg.getValue(expr, global) catch( e : Dynamic ) {
				Sys.println("Error " + e + (isCi ? "" : haxe.CallStack.toString(haxe.CallStack.exceptionStack())));
				return true;
			}
			if( v == null ) {
				Sys.println("Unknown var " + expr);
				return true;
			}
			switch( v.v ) {
			case VString(_, _):
			if( v.hint == HNone )
				v.hint = HNoEscape;
			default:
			}
			Sys.println(dbg.eval.valueStr(v) + " : " + dbg.eval.valueTypeStr(v));
			var fields = dbg.eval.getFields(v);
			if( fields != null )
				for( f in fields ) {
					var fv = dbg.eval.readField(v, f);
					Sys.println("  " + f + " = " + dbg.eval.valueStr(fv) + " : " + dbg.eval.valueTypeStr(fv));
				}
			switch( v.v ) {
			case VClosure(_):
				var stack = dbg.getClosureStack(v.v);
				for( s in stack )
					Sys.println("  "+frameStr(s));
			default:
			}
		case "watch", "rwatch":
			var expr = nextArg();
			var v = if( Debugger.DEBUG ) dbg.getRef(expr) else try dbg.getRef(expr) catch( e : Dynamic ) {
				Sys.println("Error " + e + (isCi ? "" : haxe.CallStack.toString(haxe.CallStack.exceptionStack())));
				return true;
			};
			if( v == null ) {
				Sys.println("Unknown var " + expr);
				return true;
			}
			if( v.ptr == null ) {
				Sys.println("Can't watch undefined var");
				return true;
			}
			try {
				dbg.watch(v, cmd == "rwatch");
			} catch( e : Dynamic ) {
				Sys.println("Error " + e + (isCi ? "" : haxe.CallStack.toString(haxe.CallStack.exceptionStack())));
				return true;
			}
			Sys.println("Watching " + (isCi ? "" : v.ptr.toString() + ":") + dbg.eval.typeStr(v.t) + " " + dbg.eval.valueStr(dbg.eval.fetch(v)));
		case "unwatch":
			var param = nextArg();
			var count = 0;
			for( w in dbg.getWatches() )
				if( param == null || w.ptr.toString() == param ) {
					dbg.unwatch(w);
					count++;
				}
			Sys.println("Unwatch " + count + " addresses");
		case "clear":
			switch( args.length ) {
			case 0:
				clearBP();
			case 1:
				var parts = args[0].split(":");
				var line = Std.parseInt(parts[parts.length - 1]);
				if( line != null ) parts.pop();
				var file = parts.join(":");
				var count = 0;
				for( b in breaks.copy() )
					if( (file == "" || b.file == file) && (line == null || b.line == line) ) {
						dbg.removeBreakpoint(b.file, b.line);
						breaks.remove(b);
						count++;
					}
				Sys.println(count + " breakpoints removed");
			}
		case "delete", "d":
			clearBP();
		case "next", "n":
			handleResult(dbg.step(Next));
		case "step", "s":
			handleResult(dbg.step(Into));
		case "finish":
			handleResult(dbg.step(Out));
		case "thread":
			var arg = args.shift();
			if( arg != null ) {
				var tid = Std.parseInt(args.shift());
				if( tid != null ) tid = dbg.getThreads()[tid];
				if( tid != null ) dbg.setCurrentThread(tid);
			}
			Sys.println(dbg.getThreadName(dbg.currentThread));
		case "info":
			function printVar( name : String ) {
				var v = dbg.getValue(name);
				Sys.println(" " + name+" = " + (v == null ? "???" : dbg.eval.valueStr(v) + " : " + dbg.eval.valueTypeStr(v)));
			}
			function printDebugRegs( kind : Debugger.DebugRegsKind, ?fidx : Int ) {
				var ctx = fidx == null ? dbg.getDebugContext() : 'fidx=$fidx';
				if( ctx == null ) {
					Sys.println("No stack frame available");
					return;
				}
				Sys.println(ctx);
				for( l in dbg.getDebugRegs(kind, fidx) )
					Sys.println("  " + l);
			}
			switch( args.shift() ) {
			case "args":
				for( name in dbg.getCurrentVars(true) )
					printVar(name);
			case "locals":
				for( name in dbg.getCurrentVars(false) )
					printVar(name);
			case "variables":
				for( name in dbg.getCurrentVars(true).concat(dbg.getCurrentVars(false)) )
					printVar(name);
			case "threads":
				var cur = dbg.currentThread;
				var stack = dbg.currentStackFrame;
				var index = 0;
				for( tid in dbg.getThreads() ) {
					dbg.setCurrentThread(tid);
					Sys.println((tid == cur ? "*" : " ")+" Thread "+(index++)+"("+tid+") "+frameStr(dbg.getBackTrace()[0]));
				}
				dbg.setCurrentThread(cur);
				dbg.currentStackFrame = stack;
			case "statics":
				var cl = dbg.getCurrentClass();
				if( cl == null )
					Sys.println("Class not found");
				else {
					Sys.println("Class "+cl);
					var fields = dbg.getClassStatics(cl);
					for( f in fields )
						printVar(cl+"."+f);
				}
			case "dbg_hlregs":
				printDebugRegs(HLRegs);
			case "dbg_regs":
				printDebugRegs(Regs);
			case "dbg_oppos":
				var fidx = Std.parseInt(args.shift());
				var from = Std.parseInt(args.shift());
				var to = Std.parseInt(args.shift());
				if( fidx == null || from == null || to == null )
					Sys.println("Usage: info dbg_oppos <fidx> <from op> <to op>");
				else
					for( l in dbg.getOpPositions(fidx, from, to) )
						Sys.println("  " + l);
			case "dbg_natregs":
				printDebugRegs(NatRegs, Std.parseInt(args.shift()));
			default:
				Sys.println("Unknown info request");
			}
		case "catch":
			var arg = args.shift();
			switch( arg ) {
			case "throw":
				dbg.breakOnThrow = true;
			case "uncaught":
				dbg.breakOnThrow = false;
			default:
				Sys.println("Invalid catch mode");
			}
		case "set":
			var all = args.join(" ").split("=");
			var expr = all.shift();
			var value = all.join("=");
			if( expr == "" || value == null || value == "" ) {
				Sys.println("Syntax: set <expr>=<value>");
				return true;
			}
			var value = dbg.setValue(expr,value);
			if( value == null )
				Sys.println("Failed to set expression");
			else
				Sys.println(dbg.eval.valueStr(value) + " : " + dbg.eval.valueTypeStr(value));
		case "cd":
			try Sys.setCwd(args.shift()) catch( e : Dynamic ) Sys.println(""+e);
		default:
			Sys.println("Unknown command " + r);
		}
		return true;
	}

	static function main() {
		new Main().init();
	}

}
