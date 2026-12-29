from sqlalchemy import String, UniqueConstraint
from sqlalchemy.orm import Mapped, mapped_column

from app.core.database import Base
from app.models.mixins import TimestampMixin, UUIDPrimaryKeyMixin


class Supermarket(UUIDPrimaryKeyMixin, TimestampMixin, Base):
    """A store: the same chain has one row per locality."""

    __tablename__ = "supermarkets"
    __table_args__ = (
        UniqueConstraint(
            "name",
            "locality",
            name="uq_supermarkets_name_locality",
            postgresql_nulls_not_distinct=True,
        ),
    )

    name: Mapped[str] = mapped_column(String(200))
    locality: Mapped[str | None] = mapped_column(String(200))
