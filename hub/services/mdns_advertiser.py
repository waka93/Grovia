"""M13: mDNS advertiser — generates and persists a stable hub UUID on first run,
included in TXT records so Flutter can detect hub identity changes.
"""

import socket
import uuid as _uuid_module

from zeroconf import ServiceInfo, Zeroconf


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
    def __init__(self, port: int = 8080, db_factory=None):
        self.port = port
        self._db_factory = db_factory
        self._zeroconf: Zeroconf | None = None
        self._info: ServiceInfo | None = None

    def start(self) -> None:
        # M13: resolve stable hub UUID
        hub_uuid = "unknown"
        if self._db_factory is not None:
            try:
                hub_uuid = _get_or_create_hub_uuid(self._db_factory)
            except Exception:
                pass

        self._zeroconf = Zeroconf()
        self._info = ServiceInfo(
            "_planthub._tcp.local.",
            "Grovia Hub._planthub._tcp.local.",
            addresses=[socket.inet_aton(socket.gethostbyname(socket.gethostname()))],
            port=self.port,
            # M13: include hub_uuid in TXT record so Flutter can detect hub changes
            properties={"version": "1", "api": "/api", "hub_uuid": hub_uuid},
        )
        self._zeroconf.register_service(self._info)

    def stop(self) -> None:
        if self._zeroconf and self._info:
            self._zeroconf.unregister_service(self._info)
            self._zeroconf.close()
