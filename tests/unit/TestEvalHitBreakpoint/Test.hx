class Unit {
	var id : Int;

	public function new( id : Int ) {
		this.id = id;
	}

	public function getId() {
		return id;
	}

	public function update( dt : Int ) {
		var x = id + dt;
		trace(x);
	}
}

class Test {
	static function main() {
		var u = new Unit(1);
		u.update(10);
		u.update(20);
		trace(u.getId());
		trace(stepped(1));
	}

	static function condBreak( n : Int ) {
		trace(n);
	}

	static function stepped( n : Int ) {
		var r = 1;
		if( n > 0 ) condBreak(n);
		r += n;
		return r;
	}
}
