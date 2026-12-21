class Test {
	static function digits( a : Int, b : Int, c : Int, d : Int, e : Int, f : Int, g : Int ) {
		return ((((((a * 10) + b) * 10 + c) * 10 + d) * 10 + e) * 10 + f) * 10 + g;
	}

	static function main() {
		var x = digits(1, 2, 3, 4, 5, 6, 7);
		trace(x);
		trace(x);
	}

	static function digits4( a : Int, b : Int, c : Int, d : Int ) {
		return ((a * 10 + b) * 10 + c) * 10 + d;
	}
}
