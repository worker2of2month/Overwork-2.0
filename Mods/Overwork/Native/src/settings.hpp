#pragma once

enum class Language { English, Russian };
enum class AudioCategory { music, sound, voice };

struct Settings {
    int volume = 100;       // master, 0-100
    int musicVolume = 100;  // 0-100
    int soundVolume = 100;  // sound effects, 0-100
    int voiceVolume = 100;  // text blips and voices, 0-100
    bool fullscreen = false;
    bool wasd = true;
    int scale = 1;
    bool screenShake = true;
    bool showFps = false;
    bool muteUnfocused = false;
    Language language = Language::English;
};

Settings loadSettings();
void saveSettings(const Settings& settings);
void applySettings(const Settings& settings);
bool gameFullscreen();
void setGameFullscreen(bool enabled);
const Settings& activeSettings();
const char* uiText(const char* english, const char* russian);
bool hasOverworldSave();
// Gain (0..1) for a mixer category; safe to call from the audio thread.
float categoryVolume(AudioCategory category);
// Applies the master volume, muting it while the window is unfocused if requested. Call once per frame.
void updateMasterVolume();
// Draws per-frame overlays controlled by settings (FPS counter). Call inside BeginDrawing/EndDrawing.
void drawSettingsOverlay();
