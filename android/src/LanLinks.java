package io.github.nore07.doubleplayergames.lan;

import java.net.Inet4Address;
import java.net.InetAddress;
import java.net.InterfaceAddress;
import java.net.NetworkInterface;
import java.net.SocketException;
import java.util.Enumeration;
import java.util.Locale;

/** Directly attached Wi-Fi, Ethernet and Android tethering links. Never resolve user input. */
final class LanLinks {
    private LanLinks() {}

    static boolean usable(String name, InetAddress ip, int prefix) {
        if (!(ip instanceof Inet4Address) || !(ip.isSiteLocalAddress() || ip.isLinkLocalAddress())
                || prefix < 1 || prefix > 32) return false;
        String label = name.toLowerCase(Locale.ROOT);
        return label.startsWith("wlan") || label.startsWith("wifi") || label.startsWith("swlan")
                || label.startsWith("ap") || label.startsWith("sap") || label.startsWith("softap")
                || label.startsWith("eth") || label.startsWith("rndis") || label.startsWith("bridge")
                || label.startsWith("br-") || label.startsWith("br0") || label.startsWith("p2p")
                || label.startsWith("wlan_br") || label.startsWith("wl") || label.startsWith("hotspot");
    }

    static String list() {
        StringBuilder rows = new StringBuilder();
        try {
            Enumeration<NetworkInterface> networks = NetworkInterface.getNetworkInterfaces();
            while (networks != null && networks.hasMoreElements()) {
                NetworkInterface network = networks.nextElement();
                if (network.isLoopback() || network.isPointToPoint() || !network.isUp()) continue;
                for (InterfaceAddress link : network.getInterfaceAddresses()) {
                    InetAddress ip = link.getAddress();
                    int prefix = link.getNetworkPrefixLength();
                    if (!usable(network.getName(), ip, prefix)) continue;
                    if (rows.length() != 0) rows.append(',');
                    rows.append(ip.getHostAddress()).append('/').append(prefix);
                }
            }
        } catch (SocketException | SecurityException | NullPointerException ignored) {
            // Some Android releases fail enumeration during a hotspot transition.
        }
        return rows.toString();
    }
}
