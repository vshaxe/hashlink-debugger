class Test {

	static function bp() {}

	static var sink : Float = 0;
	static function use( v : Float ) { sink += v; }

	static function cpuRegs( a : Int, b : Int ) : Int {
		var sum = a + b;
		var diff = a - b;
		bp();
		use(a); use(b); use(sum); use(diff);
		return sum + diff;
	}

	static function fpuRegs( x : Float, y : Float ) : Float {
		var mul = x * y;
		var add = x + y;
		bp();
		use(x); use(y); use(mul); use(add);
		return mul + add;
	}

	static function mixed( i : Int, f : Float, s : String ) : Int {
		var len = s.length;
		var scaled = f * 2.0;
		bp();
		use(i); use(f); use(s.length); use(len); use(scaled);
		return i + len + Std.int(scaled);
	}

	static function spilled( n : Int ) : Int {
		var v0=n+0, v1=n+1, v2=n+2, v3=n+3, v4=n+4, v5=n+5;
		var v6=n+6, v7=n+7, v8=n+8, v9=n+9, v10=n+10, v11=n+11;
		var v12=n+12, v13=n+13, v14=n+14, v15=n+15, v16=n+16, v17=n+17;
		var v18=n+18, v19=n+19;
		bp();
		use(v0); use(v9); use(v15); use(v19);
		return v0+v1+v2+v3+v4+v5+v6+v7+v8+v9
			+v10+v11+v12+v13+v14+v15+v16+v17+v18+v19;
	}

	static function captured() {
		var outer = 42;
		var fn = function(x:Int) {
			bp();
			use(outer); use(x);
		};
		fn(7);
	}

	static function main() {
		trace(cpuRegs(10, 3));
		trace(fpuRegs(1.5, 4.0));
		trace(mixed(5, 2.5, "hello"));
		trace(spilled(100));
		captured();
		trace(sink);
	}
}
