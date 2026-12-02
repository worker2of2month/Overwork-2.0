#pragma once

enum class Language { English, Russian };

struct Settings {
    int volume = 100;
    bool fullscreen = false;
    bool wasd = true;
    int scale = 1;
    bool safeMode = false;
    int discordVisibility = 0;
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
