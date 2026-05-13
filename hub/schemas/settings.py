from typing import Literal, Optional

from pydantic import BaseModel


class SettingsUpdate(BaseModel):
    suggestion_mode: Optional[Literal["static", "gpt"]] = None  # M11
    gpt_api_key: Optional[str] = None
    irrigation_cap_seconds: Optional[int] = None


class SettingsResponse(BaseModel):
    suggestion_mode: str
    gpt_api_key: Optional[str]
    irrigation_cap_seconds: int
