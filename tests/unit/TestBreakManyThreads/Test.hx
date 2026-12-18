class Test {
	static var sums = [for( i in 0...4 ) 0];

	static function twice( x : Int ) {
		var y = x * 2;
		return y;
	}

	static function work( id : Int ) {
		var sum = 0;
		for( i in 0...500 )
			sum += twice(i);
		sums[id] = sum;
	}

	static function main() {
		var done = new sys.thread.Lock();
		for( id in 0...4 )
			sys.thread.Thread.create(function() {
				work(id);
				done.release();
			});
		for( _ in sums )
			done.wait();
		var total = Lambda.fold(sums, (a, b) -> a + b, 0);
		trace(total);
	}
}
