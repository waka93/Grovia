import httpx


class SpeciesClient:
    def __init__(self, openplantbook_token: str, trefle_token: str):
        self.openplantbook_token = openplantbook_token
        self.trefle_token = trefle_token

    async def _fetch_openplantbook(self, query: str) -> dict | None:
        if not self.openplantbook_token:
            return None
        async with httpx.AsyncClient() as client:
            try:
                r = await client.get(
                    "https://open.plantbook.io/api/v1/plant/search/",
                    params={"alias": query},
                    headers={"Authorization": f"Token {self.openplantbook_token}"},
                    timeout=10,
                )
                if r.status_code != 200:
                    return None
                data = r.json()
                results = data.get("results", [])
                if not results:
                    return None
                pid = results[0]["pid"]
                detail = await client.get(
                    f"https://open.plantbook.io/api/v1/plant/detail/{pid}/",
                    headers={"Authorization": f"Token {self.openplantbook_token}"},
                    timeout=10,
                )
                return detail.json() if detail.status_code == 200 else None
            except Exception:
                return None

    async def _fetch_trefle(self, query: str) -> dict | None:
        if not self.trefle_token:
            return None
        async with httpx.AsyncClient() as client:
            try:
                r = await client.get(
                    "https://trefle.io/api/v1/plants/search",
                    params={"q": query, "token": self.trefle_token},
                    timeout=10,
                )
                if r.status_code != 200:
                    return None
                data = r.json().get("data", [])
                return data[0] if data else None
            except Exception:
                return None

    @staticmethod
    def _map_openplantbook(data: dict) -> dict:
        thresholds = {}
        if "min_soil_moist" in data and "max_soil_moist" in data:
            thresholds["soil_moisture"] = {
                "desired_min": float(data["min_soil_moist"]),
                "desired_max": float(data["max_soil_moist"]),
                "source": "openplantbook",
            }
        if "min_temp" in data and "max_temp" in data:
            thresholds["temperature"] = {
                "desired_min": float(data["min_temp"]),
                "desired_max": float(data["max_temp"]),
                "source": "openplantbook",
            }
        if "min_light_lux" in data and "max_light_lux" in data:
            thresholds["light"] = {
                "desired_min": float(data["min_light_lux"]),
                "desired_max": float(data["max_light_lux"]),
                "source": "openplantbook",
            }
        return thresholds

    @staticmethod
    def _map_trefle(data: dict) -> dict:
        thresholds = {}
        gh = data.get("ground_humidity")
        if gh is not None:
            pct = gh / 10 * 100
            thresholds["soil_moisture"] = {
                "desired_min": round(pct, 1),
                "desired_max": round(pct, 1),
                "source": "trefle",
            }
        min_t = (data.get("minimum_temperature") or {}).get("deg_c")
        max_t = (data.get("maximum_temperature") or {}).get("deg_c")
        if min_t is not None and max_t is not None:
            thresholds["temperature"] = {
                "desired_min": float(min_t),
                "desired_max": float(max_t),
                "source": "trefle",
            }
        light = data.get("light")
        if light is not None:
            lux = light / 10 * 100000
            thresholds["light"] = {
                "desired_min": round(lux, 1),
                "desired_max": round(lux, 1),
                "source": "trefle",
            }
        ph_min = data.get("ph_minimum")
        ph_max = data.get("ph_maximum")
        if ph_min is not None and ph_max is not None:
            thresholds["ph"] = {
                "desired_min": float(ph_min),
                "desired_max": float(ph_max),
                "source": "trefle",
            }
        return thresholds

    async def search(self, query: str) -> list[dict]:
        try:
            ob_data = await self._fetch_openplantbook(query)
        except Exception:
            ob_data = None
        if ob_data:
            return [{"thresholds": self._map_openplantbook(ob_data)}]

        try:
            trefle_data = await self._fetch_trefle(query)
        except Exception:
            trefle_data = None
        if trefle_data:
            return [{"thresholds": self._map_trefle(trefle_data)}]

        return []
