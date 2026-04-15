from __future__ import annotations

import os
import subprocess
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[2]

pytestmark = pytest.mark.postgres


class DbtResult:
    def __init__(self, process: subprocess.CompletedProcess[str]) -> None:
        self.stdout = process.stdout
        self.stderr = process.stderr
        self.returncode = process.returncode


def _write_postgres_profile(profiles_dir: Path) -> bool:
    required = [
        "POSTGRES_HOST",
        "POSTGRES_USER",
        "POSTGRES_PASSWORD",
        "POSTGRES_DATABASE",
        "POSTGRES_SCHEMA",
    ]
    if any(not os.getenv(key) for key in required):
        return False

    profile = f"""
data_test_hooks:
  target: postgres
  outputs:
    postgres:
      type: postgres
      host: {os.environ["POSTGRES_HOST"]}
      user: {os.environ["POSTGRES_USER"]}
      password: {os.environ["POSTGRES_PASSWORD"]}
      dbname: {os.environ["POSTGRES_DATABASE"]}
      schema: {os.environ["POSTGRES_SCHEMA"]}
      port: {os.getenv("POSTGRES_PORT", "5432")}
      threads: 4
""".strip()
    (profiles_dir / "profiles.yml").write_text(profile + "\n", encoding="utf-8")
    return True


@pytest.fixture()
def postgres_dbt_runner(project_dir: Path, profiles_dir: Path):
    if not _write_postgres_profile(profiles_dir):
        pytest.skip("Postgres credentials are not configured")

    def run(args: list[str], *, expect_pass: bool = True) -> DbtResult:
        process = subprocess.run(
            [
                "dbt",
                *args,
                "--target",
                "postgres",
                "--project-dir",
                str(project_dir),
                "--profiles-dir",
                str(profiles_dir),
            ],
            cwd=ROOT,
            env=os.environ.copy(),
            text=True,
            capture_output=True,
            check=False,
        )
        result = DbtResult(process)
        if expect_pass and result.returncode != 0:
            raise AssertionError(f"dbt command failed\nSTDOUT:\n{result.stdout}\nSTDERR:\n{result.stderr}")
        if not expect_pass and result.returncode == 0:
            raise AssertionError(f"dbt command unexpectedly passed\nSTDOUT:\n{result.stdout}")
        return result

    return run


def test_unsupported_adapter_constraint_helpers_fail_fast(postgres_dbt_runner):
    postgres_dbt_runner(["deps"])
    postgres_dbt_runner(["seed"])
    postgres_dbt_runner(["run"])
    result = postgres_dbt_runner(["test", "--select", "constraint_primary_key"], expect_pass=False)

    output = result.stdout + result.stderr
    assert "create_primary_key is not implemented for adapter postgres" in output
