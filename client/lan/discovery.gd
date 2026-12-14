extends RefCounted

const Catalog := preload("res://arcade/catalog.gd")
const Wire := preload("res://lan/wire.gd")
const PORT := 42175
const LOOPBACK := "127.0.0.1"
const QUERY := "DPG-LAN/1?"
const TTL := 4200

var socket: PacketPeerUDP
var found := {}
var offer := {}
var target := ""
var port := 0
var next := 0
var nonce := ""


static func local_ip(address: String) -> bool:
	if address == LOOPBACK:
		return true
	var parts := address.split(".")
	if parts.size() != 4 or not address.is_valid_ip_address():
		return false
	for piece in parts:
		if piece != str(piece.to_int()) or piece.to_int() < 0 or piece.to_int() > 255:
			return false
	var a := int(parts[0])
	var b := int(parts[1])
	return a == 10 or (a == 192 and b == 168) or (a == 172 and b >= 16 and b <= 31) or (a == 169 and b == 254)


static func addresses() -> PackedStringArray:
	var result := PackedStringArray()
	for ip in IP.get_local_addresses():
		if local_ip(ip) and ip != LOOPBACK and ip not in result:
			result.append(ip)
	return result


func share(udp_port: int, game: String, owner: Dictionary, local_test := false) -> Error:
	stop()
	socket = PacketPeerUDP.new()
	offer = {"game":game,"owner":owner}
	return socket.bind(udp_port,LOOPBACK if local_test else "0.0.0.0")


func search(udp_port: int, local_test := false) -> Error:
	stop()
	port = udp_port
	target = LOOPBACK if local_test else "255.255.255.255"
	nonce = Crypto.new().generate_random_bytes(8).hex_encode()
	socket = PacketPeerUDP.new()
	var code := socket.bind(0,LOOPBACK if local_test else "0.0.0.0")
	if code == OK:
		socket.set_broadcast_enabled(not local_test)
	return code


func pump(now: int) -> bool:
	if not socket or not socket.is_bound():
		return false
	var changed := false
	if not target.is_empty() and now >= next:
		next = now + 1200
		socket.set_dest_address(target, port)
		socket.put_packet((QUERY+nonce).to_ascii_buffer())
	for address in found.keys():
		if now >= found[address].until:
			found.erase(address)
			changed = true
	for i in mini(24,socket.get_available_packet_count()):
		var packet := socket.get_packet()
		var ip := socket.get_packet_ip()
		if not local_ip(ip) or packet.size() > 512:
			continue
		if not offer.is_empty():
			var query := packet.get_string_from_ascii()
			if query.length() != QUERY.length()+16 or not query.begins_with(QUERY):
				continue
			var code := query.substr(QUERY.length())
			if not code.is_valid_hex_number():
				continue
			offer.nonce = code
			socket.set_dest_address(ip,socket.get_packet_port())
			socket.put_packet(Wire.encode(offer))
		elif socket.get_packet_port() == port:
			var ad := Wire.decode(packet,512)
			if ad.get("nonce") != nonce or not Wire.valid_profile(ad.get("owner")):
				continue
			if ad.get("game") != "party" and not Catalog.GAMES.has(ad.get("game")):
				continue
			if not found.has(ip) and found.size() >= 16:
				continue
			if not found.has(ip) or ad.owner != found[ip].owner or ad.game != found[ip].game:
				changed = true
			found[ip] = {"owner":ad.owner,"game":ad.game,"until":now+TTL}
	return changed


func stop() -> void:
	if socket:
		socket.close()
	socket = null
	found.clear()
	offer.clear()
	target = ""
	next = 0
