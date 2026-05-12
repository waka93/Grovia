from zeroconf import ServiceInfo, Zeroconf
import socket


class MdnsAdvertiser:
    def __init__(self, port: int = 8080):
        self.port = port
        self._zeroconf: Zeroconf | None = None
        self._info: ServiceInfo | None = None

    def start(self) -> None:
        self._zeroconf = Zeroconf()
        self._info = ServiceInfo(
            "_planthub._tcp.local.",
            "Grovia Hub._planthub._tcp.local.",
            addresses=[socket.inet_aton(socket.gethostbyname(socket.gethostname()))],
            port=self.port,
            properties={"version": "1", "api": "/api"},
        )
        self._zeroconf.register_service(self._info)

    def stop(self) -> None:
        if self._zeroconf and self._info:
            self._zeroconf.unregister_service(self._info)
            self._zeroconf.close()
