enum E {
	A( x : Int, s : String );
	B;
}

class Point {
	public var x : Int;
	public var y : Int;
	public inline function new( x : Int, y : Int ) {
		this.x = x;
		this.y = y;
	}
	@:keep public function sum() {
		return x + y;
	}
}

class Test {
	static function value( e : E ) {
		return switch( e ) {
		case A(x, _): x;
		case B: 0;
		}
	}

	static function apply( f : Int -> Int ) {
		return f(1);
	}

	static function main() {
		var n = Std.parseInt("5");
		var name = "n" + n;
		var p = new Point(n, 2);
		var e = A(n, name);
		var total = p.sum() + value(e);
		stop();
		trace(total);
		trace(p.sum());
		trace(value(e));
	}

	static function stop() {
	}
}
