// drives the VSCode adapter with the commands of hld.Main, and prints what it answers the same way
class AdapterCli extends HLAdapter {

	static var hlBin = "hl";
	static var port = 5001;
	static var hotReload = false;
	static var program : String;
	static var commands : Array<String> = [];

	var breaks : Array<{ file : String, line : Int, condition : String }>;
	var started : Bool;
	var waitStop : Bool;
	var threadId : Int;
	var frameId : Int;
	var answer : Dynamic;

	function new() {
		super();
		breaks = [];
		started = false;
		waitStop = false;
		threadId = 0;
		frameId = 0;
	}

	override function sendResponse( response : Dynamic ) {
		answer = response.body;
	}

	override function sendErrorResponse( response : Dynamic, code : Dynamic, ?format : String, ?variables : Dynamic, ?dest : Dynamic ) {
		fail(format);
	}

	override function sendEvent( event : Dynamic ) {
		var body = event.body;
		switch( (event.event : String) ) {
		case "initialized":
			js.Node.setImmediate(nextCommands);
		case "stopped":
			threadId = body.threadId;
			frameId = 0;
			switch( (body.text : String) ) {
			case _ if( body.reason == "data breakpoint" ):
				var w = dbg.watchBreak;
				Sys.println("Watch change " + dbg.eval.typeStr(w.t) + " = " + dbg.eval.valueStr(dbg.eval.fetch(w)) + " at " + getFrames()[0]);
			case "Access Violation":
				Sys.println("*** an error has occurred, paused ***");
			case "Stack Overflow":
				Sys.println("*** stack overflow, paused ***");
			case exception:
				Sys.println("Thread paused " + getFrames()[0]);
				if( exception != null )
					Sys.println("Exception: " + exception);
			}
			if( waitStop ) {
				waitStop = false;
				js.Node.setImmediate(nextCommands);
			}
		case "terminated":
			Sys.println("Process has exit");
			Sys.exit(0);
		case "output" if( body.category != "stdout" ):
			Sys.stderr().writeString(body.output);
		default:
		}
	}

	static function fail( msg : String ) {
		HLAdapter.inst?.proc?.kill("SIGKILL");
		Sys.stderr().writeString(msg + "\n");
		Sys.exit(1);
	}

	function request( handler : Dynamic, args : Dynamic ) : Dynamic {
		answer = null;
		handler({ body : {} }, args);
		return answer;
	}

	function getFrames() : Array<String> {
		var frames : Array<Dynamic> = request(stackTraceRequest, { threadId : threadId }).stackFrames;
		var infos = dbg.getBackTrace();
		return [for( i => f in frames ) {
			var info = infos[i];
			if( info == null || f.source == null )
				f.name;
			else
				info.file + ":" + f.line + (info.context == null ? "" : " (" + info.context.obj.name + "::" + info.context.field + ")");
		}];
	}

	function printVariables( ref : Int, prefix : String, skip = 0 ) {
		var vars : Array<Dynamic> = request(variablesRequest, { variablesReference : ref }).variables;
		for( v in vars.slice(skip) ) {
			if( v.type == "" ) // the fields of a parent class
				printVariables(v.variablesReference, prefix);
			else
				Sys.println(prefix + v.name + " = " + (v.value == "Unknown variable" ? "???" : v.value + " : " + v.type));
		}
	}

	function printValue( expr : String ) {
		var v = request(evaluateRequest, { expression : expr, frameId : frameId });
		if( v.type == null ) {
			Sys.println(v.result == "Unknown variable" ? "Unknown var " + expr : "Error " + v.result);
			return;
		}
		Sys.println(v.result + " : " + v.type);
		if( v.namedVariables != null && v.variablesReference != 0 )
			printVariables(v.variablesReference, "  ");
	}

	function sendBreaks( file : String ) : Array<Dynamic> {
		return request(setBreakPointsRequest, {
			source : { path : haxe.io.Path.join([workspaceDirectory, file]) },
			breakpoints : [for( b in breaks ) if( b.file == file ) { line : b.line, condition : b.condition }],
		}).breakpoints;
	}

	function addBreak( fileLine : String, condition : String ) {
		var parts = fileLine.split(":");
		var line = Std.parseInt(parts.pop());
		var b = { file : parts.join(":"), line : line, condition : condition };
		breaks.push(b);
		var added = sendBreaks(b.file).pop();
		if( !added.verified ) {
			breaks.remove(b);
			Sys.println("No breakpoint set");
			return;
		}
		b.line = added.line;
		Sys.println("Breakpoint set line " + b.line + (condition == null ? "" : ", cond: " + condition));
	}

	function clearBreaks() {
		var count = breaks.length;
		var files = [for( b in breaks ) b.file => true];
		breaks = [];
		for( f in files.keys() )
			sendBreaks(f);
		Sys.println(count + " breakpoints removed");
	}

	function resumeWith( handler : Dynamic ) {
		waitStop = true;
		request(handler, { threadId : threadId });
	}

	function pauseAfter( seconds : Float ) {
		var end = haxe.Timer.stamp() + seconds;
		// not a haxe.Timer: it would only fire once the adapter has resumed, unlike VSCode messages
		function poll() {
			if( !waitStop )
				return;
			if( haxe.Timer.stamp() < end )
				js.Node.setImmediate(poll);
			else
				request(pauseRequest, { threadId : threadId });
		}
		poll();
	}

	function nextCommands() {
		while( !waitStop ) {
			if( started && (shouldRun || dbg.stoppedThread == null) )
				fail("The adapter reported a stop but the program is running");
			var c = commands.shift();
			if( c == null )
				fail("Missing q at the end of the input");
			Sys.println("> " + c);
			command(c);
		}
	}

	function command( line : String ) {
		var args = ~/[ \t]+/g.split(line);
		switch( args ) {
		case ["q"]:
			request(disconnectRequest, {});
			Sys.exit(0);
		case ["r" | "c"], ["r" | "c", _]:
			if( started )
				resumeWith(continueRequest);
			else {
				started = true;
				resumeWith(configurationDoneRequest);
			}
			if( args[1] != null )
				pauseAfter(Std.parseFloat(args[1]));
		case ["n"]:
			resumeWith(nextRequest);
		case ["s"]:
			resumeWith(stepInRequest);
		case ["finish"]:
			resumeWith(stepOutRequest);
		case ["b", fileLine], ["b", fileLine, _]:
			addBreak(fileLine, args[2]);
		case ["clear" | "delete"]:
			clearBreaks();
		case ["bt"]:
			for( f in getFrames() )
				Sys.println(f);
		case ["f", frame]:
			frameId = Std.parseInt(frame);
			Sys.println(getFrames()[frameId]);
		case ["up"]:
			var frames = getFrames();
			if( frameId < frames.length - 1 )
				frameId++;
			Sys.println(frames[frameId]);
		case ["p", expr]:
			printValue(expr);
		case ["info", kind = "variables" | "locals"]:
			var scope = request(scopesRequest, { frameId : frameId }).scopes[0];
			printVariables(scope.variablesReference, " ", kind == "locals" ? dbg.getCurrentVars(true).length : 0);
		case ["watch" | "rwatch", expr]:
			var v = dbg.getRef(expr);
			dbg.watch(v, args[0] == "rwatch");
			Sys.println("Watching " + dbg.eval.typeStr(v.t) + " " + dbg.eval.valueStr(dbg.eval.fetch(v)));
		case ["catch", mode]:
			request(setExceptionBreakPointsRequest, { filters : mode == "throw" ? ["all"] : [] });
		default:
			fail("Command not supported by AdapterCli: " + line);
		}
	}

	static function parseArgs( args : Array<String> ) {
		while( args.length > 0 ) {
			var a = args.shift();
			switch( a ) {
			case "--ci":
			case "--cmd": hlBin = args.shift();
			case "-port": port = Std.parseInt(args.shift());
			case "--hot-reload": hotReload = true;
			case "--input":
				var words = [];
				~/"([^"]*)"|[^\s"]+/g.map(sys.io.File.getContent(args.shift()), function(r) {
					words.push(r.matched(1) ?? r.matched(0));
					return "";
				});
				parseArgs(words);
			case _ if( a.charCodeAt(0) == "-".code ): fail("Option not supported by AdapterCli: " + a);
			case _ if( program == null ): program = a;
			default: commands.push(a);
			}
		}
	}

	static function main() {
		parseArgs(Sys.args());
		var cwd = Sys.getCwd();
		var cli = new AdapterCli();
		cli.request(cli.initializeRequest, {});
		cli.request(cli.launchRequest, {
			program : haxe.io.Path.join([cwd, program]),
			cwd : cwd,
			classPaths : [cwd],
			port : port,
			hotReload : hotReload,
			hl : hlBin == "hl" ? null : hlBin,
		});
	}

}
