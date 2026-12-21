class Point {
	public var x : Int;

	public function new( x : Int ) {
		this.x = x;
	}

	public function getX() {
		return x;
	}
}

class Test {
	static function main() {
		var p = new Point(5);
		var k = 7;
		var a = p.x + k; // on V2, the op stepped over at this breakpoint reads p.x
		var b = p.getX() + k;
		trace(a + b);
	}
}
