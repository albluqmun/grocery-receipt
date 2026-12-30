import uuid
from datetime import date
from decimal import Decimal

from pydantic import BaseModel


class PriceHistoryEntry(BaseModel):
    ticket_id: uuid.UUID
    date: date
    supermarket_name: str
    supermarket_locality: str | None
    unit_price: Decimal
