extends RefCounted

const Catalog := preload("res://arcade/catalog.gd")
const Wire := preload("res://lan/wire.gd")
const PORT := 42177
const LOOPBACK := "127.0.0.1"
const QUERY := "DPG-LAN/2?"
const TTL := 4200

var socket: PacketPeerUDP
var found := {}
var offer := {}
var target := ""
var port := 0
var next := 0
var nonce := ""
var local_only := false


static func local_ip(address: String) -> bool:
	var parts := address.split(".")
	if parts.size() != 4 or not address.is_valid_ip_address():
		return false
	for piece in parts:
		if piece != str(piece.to_int()) or piece.to_int() < 0 or piece.to_int() > 255:
			return false
	var a := int(parts[0])
	var b := int(parts[1])
	return a == 10 or (a == 192 and b == 168) or (a == 172 and b >= 16 and b <= 31) or (a == 169 and b == 254)


static func bridge_links(rows: String) -> Dictionary:
	var result := {}
	for row in rows.split(",", false):
		var pair := row.split("/")
		if pair.size()==2 and local_ip(pair[0]) and pair[1].is_valid_int() and int(pair[1]) in range(1,33):
			result[pair[0]] = int(pair[1])
	return result


static func networks() -> Dictionary:
	var result := {}
	if OS.get_name() == "Android":
		if not Engine.has_singleton("LanNetworks"):
			return result
		var bridge = Engine.get_singleton("LanNetworks")
		return bridge_links(str(bridge.lanNetworks()))
	for info in IP.get_local_interfaces():
		var label := str(info.get("name","")).to_lower()
		if label.begins_with("tun") or label.begins_with("rmnet") or label.begins_with("ppp"):
			continue
		for ip in info.get("addresses",[]):
			if local_ip(ip):
				result[ip] = 24
	return result


static func addresses() -> PackedStringArray:
	return PackedStringArray(networks().keys())


static func _ipv4(ip: String) -> int:
	var value := 0
	for part in ip.split("."):
		value = (value<<8) | int(part)
	return value


static func broadcasts(links: Dictionary) -> Array:
	var result := []
	for ip in links:
		var bits: int = 32-links[ip]
		if bits < 2:
			continue
		var n := _ipv4(ip) | ((1<<bits)-1)
		var dest := "%d.%d.%d.%d" % [n>>24,(n>>16)&255,(n>>8)&255,n&255]
		if dest not in result and local_ip(dest):
			result.append(dest)
	return result


static func same_link(address: String, links: Dictionary) -> bool:
	if not local_ip(address):
		return false
	for ip in links:
		var bits: int = 32-links[ip]
		var host_mask := (1<<bits)-1
		var target := _ipv4(address)
		if (target>>bits) == (_ipv4(ip)>>bits) and (bits <= 1 or (target&host_mask) not in [0,host_mask]):
			return true
	return false


static func allowed(address: String, testing: bool) -> bool:
	return address == LOOPBACK if testing else same_link(address,networks())


func share(udp_port: int, game: String, owner: Dictionary, local_test := false) -> Error:
	stop()
	local_only = local_test
	socket = PacketPeerUDP.new()
	offer = {"game":game,"owner":owner}
	return socket.bind(udp_port,LOOPBACK if local_test else "0.0.0.0")


func search(udp_port: int, local_test := false) -> Error:
	stop()
	local_only = local_test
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
		# Android 同时连接 Wi-Fi 和热点时，受限广播可能只发到默认网卡。
		var destinations := [target]
		if not local_only:
			destinations = broadcasts(networks())
		for ip in destinations:
			socket.set_dest_address(ip, port)
			socket.put_packet((QUERY+nonce).to_ascii_buffer())
	for address in found.keys():
		if now >= found[address].until:
			found.erase(address)
			changed = true
	var count := mini(24,socket.get_available_packet_count())
	var links := networks() if count and not local_only else {}
	for i in count:
		var packet := socket.get_packet()
		var ip := socket.get_packet_ip()
		if packet.size() > 512 or not (ip == LOOPBACK if local_only else same_link(ip,links)):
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
