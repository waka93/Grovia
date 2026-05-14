from typing import Literal, Optional

from pydantic import BaseModel, Field, field_validator


class SettingsUpdate(BaseModel):
    suggestion_mode: Optional[Literal["static", "gpt"]] = None  # M11
    gpt_api_key: Optional[str] = Field(default=None, max_length=512)
    irrigation_cap_seconds: Optional[int] = Field(default=None, ge=1, le=3600)

    @field_validator("gpt_api_key")
    @classmethod
    def no_control_chars(cls, v: Optional[str]) -> Optional[str]:
        if v is not None and any(ord(c) < 32 for c in v):
            raise ValueError("gpt_api_key must not contain control characters")
        return v


class SettingsResponse(BaseModel):
    suggestion_mode: Literal["static", "gpt"]
    gpt_api_key: Optional[str]
    irrigation_cap_seconds: int
