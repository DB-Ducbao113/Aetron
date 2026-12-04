"""Prepare evaluator-only Walking contact counts on signed walkway support."""

from dataclasses import dataclass
from typing import Iterable


@dataclass(frozen=True)
class ContactFrame:
    frame: int
    left_contact: int | None
    right_contact: int | None
    # The custodian assigns a pass only where both contacts and plate support are verified.
    pass_id: str | None


@dataclass(frozen=True)
class ReferenceInterval:
    start_frame: int
    end_frame_exclusive: int
    left_steps: int
    right_steps: int


def prepare_reference_intervals(frames: Iterable[ContactFrame]) -> list[ReferenceInterval]:
    """Count bilateral rising edges on half-open ranges of consecutive supported frames."""
    intervals: list[ReferenceInterval] = []
    previous: ContactFrame | None = None
    first_scored_frame: int | None = None
    left_steps = right_steps = 0

    for row in frames:
        if type(row.frame) is not int or row.frame < 1:
            raise ValueError("expected a positive integer frame")
        if previous is not None and row.frame <= previous.frame:
            raise ValueError("frame IDs must be strictly increasing")

        if row.pass_id is not None:
            if not isinstance(row.pass_id, str) or not row.pass_id.strip():
                raise ValueError("expected an identified walkway pass")
            for contact in (row.left_contact, row.right_contact):
                if type(contact) is not int or contact not in (0, 1):
                    raise ValueError("expected observed binary contacts on a verified pass")

        consecutive_support = (
            previous is not None
            and row.pass_id is not None
            and row.pass_id == previous.pass_id
            and row.frame == previous.frame + 1
        )
        if consecutive_support:
            if first_scored_frame is None:
                first_scored_frame = row.frame
            left_steps += previous.left_contact == 0 and row.left_contact == 1
            right_steps += previous.right_contact == 0 and row.right_contact == 1
        elif first_scored_frame is not None:
            intervals.append(
                ReferenceInterval(first_scored_frame, previous.frame + 1, left_steps, right_steps)
            )
            first_scored_frame = None
            left_steps = right_steps = 0

        previous = row

    if first_scored_frame is not None:
        intervals.append(
            ReferenceInterval(first_scored_frame, previous.frame + 1, left_steps, right_steps)
        )
    return intervals
