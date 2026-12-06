extends RefCounted
## Fixed QR version 3-L, byte mode, mask 0. One block of 55 data + 15 parity bytes.
const N := 29
var cells := PackedInt32Array()

func _put(x:int, y:int, value:bool) -> void:
	if x >= 0 and y >= 0 and x < N and y < N:
		cells[y*N+x] = int(value)

func _mul(a:int, b:int) -> int:
	var result := 0
	while b:
		if b & 1: result ^= a
		b >>= 1
		a <<= 1
		if a & 256: a ^= 0x11d
	return result

func _encode(url:String) -> PackedByteArray:
	var raw := url.to_utf8_buffer()
	assert(raw.size() <= 53)
	var data := PackedByteArray([0x40 | (raw.size() >> 4)])
	var tail := raw.size() << 4
	for byte in raw:
		data.append((tail | (byte >> 4)) & 255)
		tail = byte << 4
	data.append(tail & 255)
	var pad := 236
	while data.size() < 55:
		data.append(pad)
		pad ^= 236 ^ 17
	var poly := [1]
	var root := 1
	for i in 15:
		poly.append(0)
		for j in range(i+1,0,-1):
			poly[j] ^= _mul(poly[j-1],root)
		root = _mul(root,2)
	var work := data.duplicate()
	work.resize(70)
	for i in 55:
		var lead := work[i]
		for j in 16: work[i+j] ^= _mul(lead,poly[j])
	data.append_array(work.slice(55))
	return data

func texture(url:String) -> ImageTexture:
	var bytes := _encode(url)
	cells.resize(N*N)
	cells.fill(-1)
	for i in N:
		_put(6,i,i%2 == 0)
		_put(i,6,i%2 == 0)
	for center in [Vector2i(3,3),Vector2i(25,3),Vector2i(3,25),Vector2i(22,22)]:
		var small:bool = center.x == 22
		var r := 2 if small else 4
		for y in range(-r,r+1):
			for x in range(-r,r+1):
				var d := maxi(absi(x),absi(y))
				_put(center.x+x,center.y+y,d != 1 if small else d != 2 and d != 4)
	for i in 15:
		var bit := (0x77c4 >> i) & 1 == 1
		if i < 8: _put(8,i if i < 6 else i+1,bit)
		else: _put(15-i if i == 8 else 14-i,8,bit)
		if i < 8: _put(N-1-i,8,bit)
		else: _put(8,N-15+i,bit)
	_put(8,N-8,true)
	var index := 0
	var up := true
	var right := N-1
	while right > 0:
		if right == 6: right -= 1
		for row in N:
			var y := N-1-row if up else row
			for x in [right,right-1]:
				if cells[y*N+x] != -1: continue
				var dark := index < 560 and ((bytes[index >> 3] >> (7-index%8)) & 1) == 1
				_put(x,y,dark != ((x+y)%2 == 0))
				index += 1
		up = not up
		right -= 2
	var img := Image.create(N+8,N+8,false,Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	for y in N:
		for x in N:
			if cells[y*N+x]: img.set_pixel(x+4,y+4,Color.BLACK)
	return ImageTexture.create_from_image(img)
