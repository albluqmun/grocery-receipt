"""allow several stores of the same supermarket, one per locality

Revision ID: 0006
Revises: 0005
Create Date: 2026-12-29
"""

from collections.abc import Sequence

from alembic import op

revision: str = "0006"
down_revision: str = "0005"
branch_labels: str | Sequence[str] | None = None
depends_on: str | Sequence[str] | None = None


def upgrade() -> None:
    op.drop_constraint("supermarkets_name_key", "supermarkets", type_="unique")
    op.create_unique_constraint(
        "uq_supermarkets_name_locality",
        "supermarkets",
        ["name", "locality"],
        postgresql_nulls_not_distinct=True,
    )


def downgrade() -> None:
    # Fails if a supermarket has several stores: merging them would lose their localities
    op.drop_constraint("uq_supermarkets_name_locality", "supermarkets", type_="unique")
    op.create_unique_constraint("supermarkets_name_key", "supermarkets", ["name"])
