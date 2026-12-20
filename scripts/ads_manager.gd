extends Node
## Unity Ads wrapper (autoload "Ads").
## On Android it talks to the UnityAdsGodot plugin; everywhere else (desktop,
## editor, missing plugin, no Game ID) every call is a safe no-op.

## Your Unity Game ID for Android (Unity Dashboard → Monetization → Ad Units).
## Ads stay off while this is empty.
const GAME_ID_ANDROID := "800545271"
## Keep true while testing: Unity serves test ads and you can't be paid for clicks.
## Set to false only for the version you publish.
const TEST_MODE := false

const REWARDED := "BP_Rewarded_Android"
const INTERSTITIAL := "BP_Interstitial_Android"
const BANNER := "BP_Banner_Android"
const RETRY_DELAY := 20.0

signal rewarded_finished(completed: bool)
signal interstitial_finished

## Debug only: pretend a rewarded ad is ready and was watched (for testing the
## continue flow on desktop). Never ships enabled: ignored in release builds.
var debug_fake_rewarded := false

var _plugin: Object = null
var _initialized := false
var _loaded := {}
var _showing := ""
var _banner_wanted := false
var _banner_on := false

func _ready() -> void:
	if GAME_ID_ANDROID.is_empty() or not Engine.has_singleton("UnityAdsGodot"):
		return
	_plugin = Engine.get_singleton("UnityAdsGodot")
	_plugin.connect("initialized", _on_initialized)
	_plugin.connect("initialization_failed", _on_initialization_failed)
	_plugin.connect("ad_loaded", _on_ad_loaded)
	_plugin.connect("ad_load_failed", _on_ad_load_failed)
	_plugin.connect("ad_completed", _on_ad_completed)
	_plugin.connect("ad_show_failed", _on_ad_show_failed)
	_plugin.connect("banner_failed", _on_banner_failed)
	# COPPA: everyone is treated as a child (non-behavioural, non-personalised
	# ads) until they say they are 13 or older. Sent before initialize().
	_apply_age()
	_plugin.initialize(GAME_ID_ANDROID, TEST_MODE)

func is_available() -> bool:
	return _plugin != null

## True until the player has answered the first-launch age question.
func needs_consent() -> bool:
	return _plugin != null and GameState.ads_age < 0

func set_player_is_adult(is_adult: bool) -> void:
	GameState.ads_age = 1 if is_adult else 0
	GameState.ads_consent = 1 if is_adult else 0
	GameState.save_progress()
	_apply_age()

func set_consent(personalized: bool) -> void:
	GameState.ads_consent = 1 if personalized else 0
	GameState.save_progress()
	_apply_age()

func _apply_age() -> void:
	if _plugin == null:
		return
	var adult := GameState.ads_age == 1
	_plugin.setNonBehavioral(not adult)
	apply_consent(adult and GameState.ads_consent != 0)

func apply_consent(personalized: bool) -> void:
	if _plugin:
		_plugin.setGdprConsent(personalized)
		_plugin.setPrivacyConsent(personalized)

func is_rewarded_ready() -> bool:
	if debug_fake_rewarded and OS.is_debug_build():
		return true
	return _initialized and _loaded.get(REWARDED, false) and _showing.is_empty()

func is_interstitial_ready() -> bool:
	return _initialized and _loaded.get(INTERSTITIAL, false) and _showing.is_empty()

func show_rewarded() -> void:
	if debug_fake_rewarded and OS.is_debug_build() and _plugin == null:
		rewarded_finished.emit.call_deferred(true)
		return
	if not is_rewarded_ready():
		rewarded_finished.emit.call_deferred(false)
		return
	_show(REWARDED)

func show_interstitial() -> void:
	if not is_interstitial_ready():
		interstitial_finished.emit.call_deferred()
		return
	_show(INTERSTITIAL)

## Ask for the bottom banner on menu/result screens; off during play.
func set_banner_visible(visible: bool) -> void:
	_banner_wanted = visible
	_apply_banner()

func _apply_banner() -> void:
	if _plugin == null or not _initialized:
		return
	var on := _banner_wanted and _showing.is_empty()
	if on != _banner_on:
		_banner_on = on
		_plugin.setBannerVisible(on)

func _on_banner_failed(_placement: String, message: String) -> void:
	# Unity keeps retrying on its own refresh cycle; just log it.
	push_warning("Unity Ads banner failed: " + message)

func _show(placement: String) -> void:
	_showing = placement
	_loaded[placement] = false
	_apply_banner()
	_plugin.show(placement)

func _load(placement: String) -> void:
	if _plugin and _initialized:
		_plugin.load(placement)

func _on_initialized() -> void:
	_initialized = true
	_load(REWARDED)
	_load(INTERSTITIAL)
	_plugin.loadBanner(BANNER)
	_apply_banner()

func _on_initialization_failed(message: String) -> void:
	push_warning("Unity Ads init failed: " + message)

func _on_ad_loaded(placement: String) -> void:
	_loaded[placement] = true

func _on_ad_load_failed(placement: String, message: String) -> void:
	push_warning("Unity Ads load failed (%s): %s" % [placement, message])
	get_tree().create_timer(RETRY_DELAY).timeout.connect(func(): _load(placement))

func _on_ad_completed(placement: String, completed: bool) -> void:
	_finish(placement, completed)

func _on_ad_show_failed(placement: String, message: String) -> void:
	push_warning("Unity Ads show failed (%s): %s" % [placement, message])
	_finish(placement, false)

func _finish(placement: String, completed: bool) -> void:
	_showing = ""
	_apply_banner()
	if placement == REWARDED:
		rewarded_finished.emit(completed)
	else:
		interstitial_finished.emit()
	_load(placement)
