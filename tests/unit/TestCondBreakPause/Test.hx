class Test {
	static var count = 0;

	static function main() {
		while( count < 300 )
			tick();
	}

	static function tick() { count++; Sys.sleep(0.016); }
}
