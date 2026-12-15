from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

from .recall_detail import MAX_RESPONSE_BYTES, MAX_RESPONSE_CHARS, MAX_RESPONSE_TOKENS, tokenize

Identifier = Annotated[str, Field(min_length=1, max_length=160, pattern=r"^[a-zA-Z0-9_.:-]+$")]
TaskType = Literal["clock_drawing", "picture_description", "semantic_fluency",
                   "trail_making_b", "delayed_recall"]
Q5_TASK_TYPES = frozenset({"trail_making_b", "delayed_recall"})
TMT_EARLY_TERMINATED = "early_terminated"
TMTStatus = Literal["completed", "timed_out", "aborted", "early_terminated"]
TMT_TIME_LIMIT_MS = 300_000
TMT_EARLY_TERMINATION_MIN_ERRORS = 5
TMT_DEMO_NODE_COUNT = 25
Scenario = Literal["completed", "partial", "error", "failed", "guideline_error"]
PROTOCOLS = {
    "clock_drawing": "cdt_1110_v1",
    "picture_description": "demo_picture_audio_v1",
    "semantic_fluency": "demo_fluency_audio_v1",
    "trail_making_b": "demo_tmt_b_v1",
    "delayed_recall": "demo_delayed_recall_v1",
}


class StrictModel(BaseModel):
    model_config = ConfigDict(extra="forbid")


class Consent(StrictModel):
    upload_allowed: bool = Field(strict=True)
    consent_version: Literal["demo_upload_v1"]


class SessionCreate(StrictModel):
    schema_version: Literal["1.0"]
    client_session_id: Identifier
    plan_id: Identifier
    locale: Literal["ko-KR"]
    consent: Consent
    expected_task_types: list[TaskType] = Field(min_length=1, max_length=5)
    scenario: Scenario = "completed"

    @model_validator(mode="after")
    def unique_tasks(self):
        if len(set(self.expected_task_types)) != len(self.expected_task_types):
            raise ValueError("Duplicate task")
        return self


class SessionReceipt(StrictModel):
    session_id: Identifier
    client_session_id: Identifier


class StepInput(StrictModel):
    step_id: Identifier
    phase: Literal["single", "learning", "recall"]
    started_elapsed_ms: int = Field(ge=0, strict=True)
    ended_elapsed_ms: int = Field(ge=0, strict=True)
    input_status: Literal["completed"]

    @model_validator(mode="after")
    def ordered_time(self):
        if self.ended_elapsed_ms < self.started_elapsed_ms:
            raise ValueError("Invalid elapsed time")
        return self


class AttemptCreate(StrictModel):
    client_attempt_id: Identifier
    task_type: TaskType
    protocol_id: Identifier
    input_status: Literal["completed"]
    steps: list[StepInput] = Field(min_length=1, max_length=2)

    @model_validator(mode="after")
    def supported_protocol(self):
        if self.protocol_id != PROTOCOLS[self.task_type]:
            raise ValueError("Unsupported demo protocol")
        phases = [step.phase for step in self.steps]
        if self.task_type == "delayed_recall":
            if phases not in (["learning"], ["learning", "recall"]):
                raise ValueError("Invalid recall phases")
            if len(self.steps) == 2:
                learning, recall = self.steps
                if learning.step_id == recall.step_id or learning.ended_elapsed_ms > recall.started_elapsed_ms:
                    raise ValueError("Invalid recall step order")
        elif phases != ["single"]:
            raise ValueError("Expected one single-phase step")
        return self


class TMTNumbers(StrictModel):
    tmt_b_status: TMTStatus
    tmt_b_elapsed_ms: Annotated[int, Field(strict=True, ge=1, le=TMT_TIME_LIMIT_MS)] | None = None
    tmt_b_commission_errors: Annotated[int, Field(strict=True, ge=0, le=int(float.fromhex("0x1.fffffep127")))] | None = None
    tmt_b_omission_errors: Annotated[int, Field(strict=True, ge=0, le=int(float.fromhex("0x1.fffffep127")))] | None = None

    tmt_b_actual_elapsed_ms: Annotated[int, Field(strict=True, ge=1, lt=TMT_TIME_LIMIT_MS)] | None = Field(
        default=None, exclude_if=lambda value: value is None,
        description="Measured time at user confirmation, supplied only for early_terminated."
    )

    @model_validator(mode="after")
    def validate_termination(self):
        if self.tmt_b_status == "timed_out" and self.tmt_b_elapsed_ms not in (None, TMT_TIME_LIMIT_MS):
            raise ValueError("Timed-out TMT-B must use the time limit")
        if self.tmt_b_status == TMT_EARLY_TERMINATED:
            if self.tmt_b_elapsed_ms != TMT_TIME_LIMIT_MS or self.tmt_b_actual_elapsed_ms is None:
                raise ValueError("Early TMT-B termination requires time score and actual elapsed time")
            if self.tmt_b_commission_errors is None or self.tmt_b_commission_errors < TMT_EARLY_TERMINATION_MIN_ERRORS:
                raise ValueError("Early TMT-B termination requires at least five commission errors")
            if self.tmt_b_omission_errors is None or not 1 <= self.tmt_b_omission_errors <= TMT_DEMO_NODE_COUNT:
                raise ValueError("Early TMT-B termination requires unconnected nodes")
        elif self.tmt_b_actual_elapsed_ms is not None:
            raise ValueError("Actual elapsed time metadata is only for early TMT-B termination")
        return self


RecallCount = Annotated[int, Field(strict=True, ge=0, le=10)]


class RecallNumbers(StrictModel):
    recall_status: Literal["completed", "aborted"]
    immediate_recall_correct: RecallCount | None = None
    delayed_recall_correct: RecallCount | None = None


RecallResponse = Annotated[str, Field(
    strict=True,
    max_length=MAX_RESPONSE_CHARS,
    description=f"At most {MAX_RESPONSE_BYTES} UTF-8 bytes and {MAX_RESPONSE_TOKENS} recall tokens. Empty is a submitted zero.",
)]


class RecallDetailInput(StrictModel):
    version: Literal["1"]
    immediate_response: RecallResponse
    delayed_response: RecallResponse

    @field_validator("immediate_response", "delayed_response")
    @classmethod
    def bounded_response(cls, value):
        if len(value.encode("utf-8")) > MAX_RESPONSE_BYTES or len(tokenize(value)) > MAX_RESPONSE_TOKENS:
            raise ValueError("Recall response exceeds its limit")
        return value


class AttemptReceipt(StrictModel):
    session_id: Identifier
    attempt_id: Identifier
    client_attempt_id: Identifier


class AssetReceipt(StrictModel):
    session_id: Identifier
    attempt_id: Identifier
    asset_id: Identifier
    received: dict


class AnalysisInput(StrictModel):
    attempt_id: Identifier
    task_type: TaskType
    input_status: Literal["completed"]
    asset_id: Identifier


class AnalysisCreate(StrictModel):
    schema_version: Literal["1.0"]
    analysis_mode: Literal["mock"]
    attempts: list[AnalysisInput] = Field(min_length=1, max_length=5)


class AnalysisReceipt(StrictModel):
    session_id: Identifier
    analysis_id: Identifier
    status: Literal["queued"]


class TaskResult(BaseModel):
    attempt_id: str | None
    client_attempt_id: str | None = None
    task_type: TaskType
    status: str
    scoring_system: str
    raw_score: float | None
    max_score: float | None
    metrics: dict
    quality_flags: list[str]
    model_version: str
    # "model": REAL_ANALYZERS 로 켠 실제 분석기가 채운 행. "mock": 고정 데모 결과.
    analysis_mode: Literal["mock", "model"] = "mock"


class DomainResult(BaseModel):
    domain_id: str
    status: str
    level: str | None
    supporting_tasks: list[TaskType]
    limitations: list[str]
    mapping_version: str


Q5_POSITIVE_CLASSES = {"Overall": "MCI_or_Dementia", "CN_vs_MCI": "MCI"}


class Q5Prediction(StrictModel):
    model_config = ConfigDict(json_schema_extra={
        "oneOf": [
            {"properties": {"task": {"const": task}, "positive_class": {"const": positive_class}}}
            for task, positive_class in Q5_POSITIVE_CLASSES.items()
        ],
    })

    status: Literal["ok"]
    task: Literal["Overall", "CN_vs_MCI"]
    positive_class: Literal["MCI_or_Dementia", "MCI"]
    score: Annotated[float, Field(ge=0, le=1, strict=True)]
    threshold: Annotated[float, Field(ge=0, le=1, strict=True)]
    threshold_mode: Literal["selected"]
    positive: Annotated[bool, Field(strict=True)]
    tmt_b_status: Literal["completed", "timed_out"]

    @model_validator(mode="after")
    def match_threshold(self):
        if self.positive_class != Q5_POSITIVE_CLASSES[self.task]:
            raise ValueError("Positive class does not match the Q5 task")
        if self.positive != (self.score >= self.threshold):
            raise ValueError("Classification does not match the threshold")
        return self


class Q5Success(Q5Prediction):
    tmt_b_status: Literal["completed", "timed_out", "early_terminated"]
    queue_wait_ms: int
    execution_ms: int
    quality_flags: list[Literal["app_protocol_differs_from_adni", "tmt_b_early_termination_reference_only"]] = Field(
        default_factory=lambda: ["app_protocol_differs_from_adni"])


class Q5Unavailable(StrictModel):
    status: Literal["not_evaluated", "failed"]
    reason: Literal["disabled", "missing_task", "missing_required_field", "tmt_b_aborted",
                    "recall_aborted", "session_expired", "queue_timeout", "adapter_timeout", "adapter_error"]
    queue_wait_ms: int | None = None
    execution_ms: int | None = None


Q5Result = Annotated[Q5Success | Q5Unavailable, Field(discriminator="status")]


class AnalysisSnapshot(BaseModel):
    schema_version: Literal["1.0"] = "1.0"
    session_id: str
    analysis_id: str
    analysis_mode: Literal["mock", "mixed"] = "mock"  # mixed: 실제 모델 행이 하나 이상
    status: Literal["queued", "processing", "succeeded", "partial", "failed", "cancelled"]
    protocol_id: str
    expected_task_types: list[TaskType]
    task_results: list[TaskResult] = Field(default_factory=list)
    q5_result: Q5Result | None = Field(default=None, exclude_if=lambda value: value is None)
    domains: list[DomainResult] = Field(default_factory=list)
    guideline_status: Literal["pending", "succeeded", "failed"] = "pending"
    guideline: dict | None = None
    guideline_error_code: str | None = None
    result_revision: str | None = None
    recommendations: list[dict] = Field(default_factory=list)


class ProgramSummary(StrictModel):
    id: Identifier
    domain_ids: list[str]
    locale: str
    version: str
    title: str
    instructions: str
    difficulty: str
    estimated_duration_sec: int | None
    recommendation_reason: str


class Health(StrictModel):
    status: Literal["ok"]
    api_version: Literal["1.0"]
    analysis_mode: Literal["mock", "mixed"]  # mixed: REAL_ANALYZERS 로 켠 실제 분석기가 있음
    guideline_mode: Literal["mock", "bedrock"] = "mock"
