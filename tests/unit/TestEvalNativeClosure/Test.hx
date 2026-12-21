class Test {
	static var sleep : Float -> Void;

	static function compute( x : Float, y : Float ) {
		var a = x * 1.5;
		var b = y * 2.5;
		var c = a + b;
		var d = a - b;
		return a + b + c + d;
	}

	static function main() {
		sleep = Sys.sleep;
		trace(compute(3, 5));
	}
}
