extends Control

const PORT := 24567
const DEFAULT_HOST := "127.0.0.1"

var status_label: Label
var room_code: LineEdit
var board: Control
var turn_label: Label
var role_label: Label
var selected_node := 1
var current_turn := 1
var player_role := "کارآگاه"
var node_positions: Dictionary = {}
var piece_positions := {"jack": 1, "detective": 10}
var peer: ENetMultiplayerPeer

func _ready() -> void:
    _build_ui()
    _draw_board()
    _refresh_status("آماده؛ برای شروع میزبان شوید یا به اتاق بپیوندید.")

func _build_ui() -> void:
    var root := VBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_theme_constant_override("separation", 12)
    root.add_theme_color_override("font_color", Color("#eee2c9"))
    add_child(root)

    var header := HBoxContainer.new()
    header.add_theme_constant_override("separation", 16)
    root.add_child(header)

    var title := Label.new()
    title.text = "نامه‌ای از وایت‌چپل"
    title.add_theme_font_size_override("font_size", 30)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "نمونه اولیه دیجیتال"
    subtitle.add_theme_color_override("font_color", Color("#c4a878"))
    header.add_child(subtitle)

    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 14)
    root.add_child(body)

    board = Control.new()
    board.custom_minimum_size = Vector2(820, 600)
    board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    board.size_flags_vertical = Control.SIZE_EXPAND_FILL
    board.draw.connect(_on_board_draw)
    board.gui_input.connect(_on_board_gui_input)
    body.add_child(board)

    var side := VBoxContainer.new()
    side.custom_minimum_size = Vector2(340, 0)
    side.add_theme_constant_override("separation", 10)
    body.add_child(side)

    var panel_title := Label.new()
    panel_title.text = "اتاق بازی"
    panel_title.add_theme_font_size_override("font_size", 22)
    side.add_child(panel_title)

    var host_button := Button.new()
    host_button.text = "ایجاد بازی (میزبان)"
    host_button.pressed.connect(_host_game)
    side.add_child(host_button)

    room_code = LineEdit.new()
    room_code.placeholder_text = "آدرس میزبان (برای نمونه 192.168.1.10)"
    room_code.text = DEFAULT_HOST
    side.add_child(room_code)

    var join_button := Button.new()
    join_button.text = "پیوستن به بازی"
    join_button.pressed.connect(_join_game)
    side.add_child(join_button)

    var separator := HSeparator.new()
    side.add_child(separator)

    role_label = Label.new()
    role_label.text = "نقش: کارآگاه (آزمایشی)"
    side.add_child(role_label)

    turn_label = Label.new()
    turn_label.text = "نوبت: ۱"
    side.add_child(turn_label)

    var move_button := Button.new()
    move_button.text = "حرکت مهره به گره انتخاب‌شده"
    move_button.pressed.connect(_move_selected)
    side.add_child(move_button)

    var jack_button := Button.new()
    jack_button.text = "نمایش مسیر جک (فقط میزبان/آزمایشی)"
    jack_button.pressed.connect(_move_jack_demo)
    side.add_child(jack_button)

    var next_button := Button.new()
    next_button.text = "پایان نوبت"
    next_button.pressed.connect(_end_turn)
    side.add_child(next_button)

    var hint := Label.new()
    hint.text = "روی یکی از گره‌های نقشه کلیک کنید. نقشه فعلی صرفاً شماتیک است و هنوز نقشه رسمی بازی نیست."
    hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    hint.add_theme_color_override("font_color", Color("#c4a878"))
    side.add_child(hint)

    status_label = Label.new()
    status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    status_label.custom_minimum_size = Vector2(0, 70)
    status_label.add_theme_color_override("font_color", Color("#d6bd91"))
    side.add_child(status_label)

    var footer := Label.new()
    footer.text = "نسخه آزمایشی — قوانین، نقشه و مسیرهای رسمی هنوز باید با دفترچه اصلی تطبیق داده شوند."
    footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    footer.add_theme_color_override("font_color", Color("#9e8a6c"))
    root.add_child(footer)

func _draw_board() -> void:
    node_positions.clear()
    var cols := 13
    var rows := 7
    var index := 1
    for y in range(rows):
        for x in range(cols):
            var px := 38.0 + float(x) * 58.0
            var py := 42.0 + float(y) * 76.0
            node_positions[index] = Vector2(px, py)
            index += 1
    board.queue_redraw()

func _on_board_draw() -> void:
    var bg := Rect2(Vector2.ZERO, board.size)
    board.draw_rect(bg, Color("#29221c"), true)
    # Decorative streets for a temporary schematic board only.
    for y in range(7):
        var yy := 42.0 + float(y) * 76.0
        board.draw_line(Vector2(24, yy), Vector2(board.size.x - 24, yy), Color("#74624b"), 2.0)
    for x in range(13):
        var xx := 38.0 + float(x) * 58.0
        board.draw_line(Vector2(xx, 20), Vector2(xx, board.size.y - 20), Color("#74624b"), 2.0)

    for id in node_positions:
        var p: Vector2 = node_positions[id]
        var fill := Color("#d9c49b") if id == selected_node else Color("#a88b62")
        board.draw_circle(p, 11, fill)
        board.draw_arc(p, 11, 0, TAU, 24, Color("#211a15"), 1.5)
        board.draw_string(ThemeDB.fallback_font, p + Vector2(-4, 4), str(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#211a15"))

    _draw_piece("jack", Color("#b74438"))
    _draw_piece("detective", Color("#4c91a8"))

func _draw_piece(kind: String, color: Color) -> void:
    var node_id: int = piece_positions[kind]
    if not node_positions.has(node_id):
        return
    var p: Vector2 = node_positions[node_id]
    var offset := Vector2(0, -17) if kind == "jack" else Vector2(0, 17)
    board.draw_circle(p + offset, 9, color)
    board.draw_arc(p + offset, 9, 0, TAU, 24, Color.WHITE, 1.5)

func _on_board_gui_input(event: InputEvent) -> void:
    if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
        var best_id := -1
        var best_dist := 18.0
        for id in node_positions:
            var d: float = event.position.distance_to(node_positions[id])
            if d < best_dist:
                best_dist = d
                best_id = id
        if best_id != -1:
            selected_node = best_id
            board.queue_redraw()
            _refresh_status("گره %d انتخاب شد." % selected_node)

func _host_game() -> void:
    peer = ENetMultiplayerPeer.new()
    var err := peer.create_server(PORT, 5)
    if err != OK:
        _refresh_status("ساخت اتاق ناموفق بود. کد خطا: %s" % err)
        return
    multiplayer.multiplayer_peer = peer
    multiplayer.peer_connected.connect(_on_peer_connected)
    multiplayer.peer_disconnected.connect(_on_peer_disconnected)
    _refresh_status("اتاق ساخته شد. بازیکنان شبکه محلی می‌توانند به IP این دستگاه و درگاه %d متصل شوند." % PORT)

func _join_game() -> void:
    var address := room_code.text.strip_edges()
    if address.is_empty():
        _refresh_status("ابتدا آدرس IP میزبان را وارد کنید.")
        return
    peer = ENetMultiplayerPeer.new()
    var err := peer.create_client(address, PORT)
    if err != OK:
        _refresh_status("اتصال ناموفق بود. کد خطا: %s" % err)
        return
    multiplayer.multiplayer_peer = peer
    multiplayer.connected_to_server.connect(_on_connected)
    multiplayer.connection_failed.connect(_on_connection_failed)
    multiplayer.server_disconnected.connect(_on_server_disconnected)
    _refresh_status("در حال اتصال به %s:%d ..." % [address, PORT])

func _on_connected() -> void:
    _refresh_status("به میزبان متصل شدید.")

func _on_connection_failed() -> void:
    _refresh_status("اتصال برقرار نشد. IP، درگاه و فایروال میزبان را بررسی کنید.")

func _on_server_disconnected() -> void:
    _refresh_status("ارتباط با میزبان قطع شد.")

func _on_peer_connected(id: int) -> void:
    _refresh_status("بازیکن %d وارد اتاق شد." % id)

func _on_peer_disconnected(id: int) -> void:
    _refresh_status("بازیکن %d خارج شد." % id)

func _move_selected() -> void:
    var network_active := not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
    if network_active and multiplayer.is_server():
        _server_move.rpc(selected_node, "detective")
    elif not network_active:
        piece_positions["detective"] = selected_node
        board.queue_redraw()
        _refresh_status("مهره کارآگاه به گره %d رفت (حالت محلی)." % selected_node)
    else:
        request_move.rpc_id(1, selected_node, "detective")

@rpc("any_peer", "reliable")
func request_move(node_id: int, piece: String) -> void:
    if not multiplayer.is_server():
        return
    if not node_positions.has(node_id) or piece != "detective":
        return
    _server_move.rpc(node_id, piece)

@rpc("authority", "call_local", "reliable")
func _server_move(node_id: int, piece: String) -> void:
    if not node_positions.has(node_id):
        return
    piece_positions[piece] = node_id
    board.queue_redraw()
    _refresh_status("مهره %s به گره %d منتقل شد." % [piece, node_id])

func _move_jack_demo() -> void:
    var network_active := not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
    if network_active and not multiplayer.is_server():
        _refresh_status("در این نمونه، حرکت آزمایشی جک فقط در میزبان فعال است.")
        return
    piece_positions["jack"] = selected_node
    board.queue_redraw()
    _refresh_status("مهره جک در گره %d قرار گرفت. این حرکت صرفاً نمایشی است و مخفی‌سازی مسیر هنوز پیاده‌سازی نشده." % selected_node)

func _end_turn() -> void:
    current_turn += 1
    turn_label.text = "نوبت: %d" % current_turn
    _refresh_status("نوبت بعدی آغاز شد. چرخه کامل چهار شب هنوز در حال توسعه است.")

func _refresh_status(message: String) -> void:
    if is_instance_valid(status_label):
        status_label.text = message
