class Test {
	static function ui8( v : Int ) : hl.UI8 {
		return v + 1;
	}

	static function ui16( v : Int ) : hl.UI16 {
		return v * 1000;
	}

	static function i64( v : Int ) : haxe.Int64 {
		return haxe.Int64.make(v, 7);
	}

	static function single( v : Int ) : Single {
		return v / 2;
	}

	static function isOdd( v : Int ) {
		return v & 1 != 0;
	}

	static function main() {
		var b = ui8(254);
		var w = ui16(60);
		var l = i64(2);
		var s = single(3);
		var o = isOdd(3);
		trace(b);
		trace(w);
		trace(l);
		trace(s);
		trace(o);
		trace(b);
		trace(w);
		trace(l);
		trace(s);
		trace(o);
	}
}
