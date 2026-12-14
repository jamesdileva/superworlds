# tests/audio/audio_service_test.gd
extends GdUnitTestSuite
## Sprint 12 (M11): procedural audio smoke — every cue generated non-empty at boot,
## music loops, pooled/flat playback calls execute headless without errors.

func test_all_streams_generated() -> void:
	for sound: StringName in [&"thud", &"slam", &"laser", &"clap", &"swing", &"whoosh", &"pickup", &"denied", &"telegraph", &"levelup", &"music"]:
		var stream: AudioStreamWAV = AudioService.get_stream(sound)
		assert_object(stream).is_not_null()
		assert_bool(stream.data.size() > 0).is_true()


func test_music_loops_forward() -> void:
	var music: AudioStreamWAV = AudioService.get_stream(&"music")
	assert_int(music.loop_mode).is_equal(AudioStreamWAV.LOOP_FORWARD)
	assert_bool(music.loop_end > 0).is_true()


func test_playback_calls_execute() -> void:
	AudioService.play_at(&"thud", Vector3.ZERO, -10.0, 1.1)
	AudioService.play_at(&"laser", Vector3(1.0, 1.0, 1.0), -8.0, 1.0)
	AudioService.play_flat(&"denied", -14.0)
	assert_bool(AudioService.get_stream(&"thud") != null).is_true()
