class Unit {
	public var id : Int;
	public var x : Int;

	public function new( id : Int ) {
		this.id = id;
		x = 0;
	}

	public function getId() {
		return id;
	}
}

class Test {
	static function main() {
		var u = new Unit(1);
		trace(u.getId() + u.x);
	}
}
