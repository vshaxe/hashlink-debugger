class Unit {
	public var id : Int;
	public var x : Int;

	public function new( id : Int ) {
		this.id = id;
		x = 0;
	}

	public function getId() {
		Sys.sleep(0.2);
		return id;
	}

	public function update( dt : Int ) {
		x += dt;
		trace(id + x);
	}
}

class Test {
	static function main() {
		var units = [new Unit(1), new Unit(2), new Unit(3)];
		for( u in units )
			u.update(10);
		trace(units[1].x);
	}
}
