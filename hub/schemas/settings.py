from typing import Literal, Optional

from pydantic import BaseModel, Field


class SettingsUpdate(BaseModel):
    suggestion_mode: Optional[Literal["static", "gpt"]] = None  # M11
    gpt_api_key: Optional[str] = Field(default=None, max_length=512, pattern=r"^sk-[A-Za-z0-9_-]+$")
    irrigation_cap_seconds: Optional[int] = Field(default=None, ge=1, le=3600)


class SettingsResponse(BaseModel):
    suggestion_mode: str
    gpt_api_key: Optional[str]
    irrigation_cap_seconds: int
