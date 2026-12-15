package io.github.nore07.doubleplayergames.lan;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/** Only expose IPv4 addresses and prefixes on local links. */
public final class LanNetworks extends GodotPlugin {
    public LanNetworks(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "LanNetworks";
    }

    @UsedByGodot
    public String lanNetworks() {
        return LanLinks.list();
    }
}
