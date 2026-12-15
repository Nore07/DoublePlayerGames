package io.github.nore07.doubleplayergames.lan;

import java.net.InetAddress;

public final class LanLinksTest {
    public static void main(String[] args) throws Exception {
        InetAddress privateIp = InetAddress.getByAddress(new byte[]{(byte)192,(byte)168,43,1});
        for (String name : new String[]{"wlan0", "wlan1", "ap0", "swlan0", "eth0", "softap0", "br0", "sap1"}) {
            if (!LanLinks.usable(name,privateIp,24)) throw new AssertionError(name);
        }
        for (String name : new String[]{"rmnet_data1", "tun0", "vpn0", "ppp0", "lo", "ccmni0"}) {
            if (LanLinks.usable(name,privateIp,24)) throw new AssertionError(name);
        }
        if (LanLinks.usable("wlan0", privateIp, 0)
                || LanLinks.usable("wlan0", InetAddress.getByAddress(new byte[]{8,8,8,8}), 24)
                || LanLinks.usable("wlan0", InetAddress.getLoopbackAddress(), 24)) throw new AssertionError();
        System.out.println("PASS: Android LAN adapter and prefix policy");
    }
}
