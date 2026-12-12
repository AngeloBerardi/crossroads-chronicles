class_name Brand
## The name and the pictures of the game: «Pikes & Banners» (title, emblem, wide logo).
## The name is a trademark of the game, not a translation: it stays the same in every language.

const NAME := "Pikes & Banners"
const VERSION := "0.5"

static func title_tex() -> Texture2D:
	return load("res://assets/art/brand/title.png")

static func emblem_tex() -> Texture2D:
	return load("res://assets/art/brand/emblem.png")

static func wide_tex() -> Texture2D:
	return load("res://assets/art/brand/logo_wide.png")

## a picture that keeps its proportions inside the given height
static func pic(tex: Texture2D, height: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(0, height)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## the line under the title
static func subtitle() -> String:
	return L.t("Compagnia di ventura e battaglie a plotoni").to_upper()

static func tagline() -> String:
	return L.t("Strategia e tattica a plotoni")

## the title screen shows this label under the buttons
static func version_line() -> String:
	return "v%s  ·  Godot 4" % VERSION
