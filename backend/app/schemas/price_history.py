from datetime import date
from decimal import Decimal

from pydantic import BaseModel


class PriceHistoryEntry(BaseModel):
    date: date
    supermarket_name: str
    supermarket_locality: str | None
    unit_price: Decimal
