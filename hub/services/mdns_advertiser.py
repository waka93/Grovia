"""M13: mDNS advertiser — generates and persists a stable hub UUID on first run,
included in TXT records so Flutter can detect hub identity changes.
"""

import logging
import socket
import uuid as _uuid_module

from zeroconf import ServiceInfo, Zeroconf

logger = logging.getLogger(__name__)


def _get_lan_ip() -> str:
    """Return the first non-loopback IPv4 address for mDNS advertisement.

    Falls back to gethostbyname if no suitable address is found.
    """
    try:
        addresses = socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET)
        for _family, _type, _proto, _canonname, sockaddr in addresses:
            ip = sockaddr[0]
            if not ip.startswith("127."):
                return ip
    except OSError:
        pass
    try:
        # Connect to a public address (no packet sent) to determine outbound interface
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.connect(("8.8.8.8", 80))
            return s.getsockname()[0]
    except OSError:
        pass
    return "127.0.0.1"


def _get_or_create_hub_uuid(db_factory) -> str:
    """Return the hub UUID from app_settings, creating it on first run."""
    from hub.models.models import AppSettings as AppSettingsModel
    db = db_factory()
    try:
        row = db.get(AppSettingsModel, "hub_uuid")
        if row:
            return row.value
        new_uuid = str(_uuid_module.uuid4())
        db.add(AppSettingsModel(key="hub_uuid", value=new_uuid))
        db.commit()
        return new_uuid
    finally:
        db.close()


class MdnsAdvertiser:
    def __init__(self, port: int = 8080, db_factory=None, mqtt_port: int = 1883):
        self.port = port
        self._db_factory = db_factory
        self._mqtt_port = mqtt_port
        self._zeroconf: Zeroconf | None = None
        self._info: ServiceInfo | None = None

    def start(self) -> None:
        # M13: resolve stable hub UUID
        hub_uuid = "unknown"
        if self._db_factory is not None:
            try:
                hub_uuid = _get_or_create_hub_uuid(self._db_factory)
            except Exception as exc:
                logger.warning("Failed to resolve hub UUID: %s", exc, exc_info=True)

        self._zeroconf = Zeroconf()
        try:
            self._info = ServiceInfo(
                "_planthub._tcp.local.",
                "Grovia Hub._planthub._tcp.local.",
                addresses=[socket.inet_aton(_get_lan_ip())],
                port=self.port,
                # M13: include hub_uuid + mqtt_port in TXT record so Flutter can use both
                properties={"version": "1", "api": "/api", "hub_uuid": hub_uuid, "mqtt_port": str(self._mqtt_port)},
            )
            self._zeroconf.register_service(self._info)
        except Exception:
            self._zeroconf.close()
            self._zeroconf = None
            raise

    def stop(self) -> None:
        if self._zeroconf and self._info:
            self._zeroconf.unregister_service(self._info)
            self._zeroconf.close()
