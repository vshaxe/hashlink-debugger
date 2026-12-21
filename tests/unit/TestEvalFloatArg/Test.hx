class Unit {
	var id : Int;

	public function new( id : Int ) {
		this.id = id;
	}

	public function half( v : Float ) {
		return v / 2;
	}

	public function update( x : Float, y : Float, n : Int ) {
		var sum = 0.;
		for( i in 0...n )
			sum += x * i + y;
		sum += x + y + n + id;
		trace(sum);
	}
}

class Test {
	static function main() {
		var u = new Unit(1);
		trace(u.half(3));
		u.update(1.25, 2.5, 4);
	}
}
