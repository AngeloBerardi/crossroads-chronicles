extends Node
## `-- --smoke --audit=FILE`: ogni testo passato da L.t() è segnato con ¤; qui si
## raccolgono quelli a schermo che non lo sono, cioè rimasti senza traduzione.

var out := ""
var seen := {}
var letters := RegEx.new()
var tick := 0

func _ready() -> void:
	L.pseudo = true
	letters.compile("[A-Za-zÀ-ÿ]{3,}")
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_d: float) -> void:
	tick += 1
	if tick % 2 == 0:
		_walk(get_tree().root)

func _exit_tree() -> void:
	var f := FileAccess.open(out + ".keys", FileAccess.WRITE)
	for k in L.missing:
		f.store_line(str(k).replace("\n", "\\n"))
	f.close()

func _walk(n: Node) -> void:
	if n is Label or n is Button or n is RichTextLabel or n is Label3D:
		_note(n, str(n.text))
	if n is LineEdit:
		_note(n, str(n.placeholder_text))
	if n is Control and n.tooltip_text != "":
		_note(n, n.tooltip_text)
	for c in n.get_children():
		_walk(c)

func _note(n: Node, text: String) -> void:
	if text == "" or letters.search(text) == null or seen.has(text):
		return
	if n is CanvasItem and not n.is_visible_in_tree():
		return
	seen[text] = true
	var f := FileAccess.open(out, FileAccess.READ_WRITE if FileAccess.file_exists(out) else FileAccess.WRITE)
	f.seek_end()
	f.store_line(text.replace("\n", "\\n"))
	f.close()
