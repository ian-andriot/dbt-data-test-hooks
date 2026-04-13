from __future__ import annotations

import os
import shutil
import subprocess
from pathlib import Path

import pytest
from dotenv import load_dotenv


ROOT = Path(__file__).resolve().parents[1]
PROJECT_TEMPLATE = ROOT / "tests" / "fixtures" / "project"

load_dotenv(ROOT / ".env")


class DbtResult:
    def __init__(self, process: subprocess.CompletedProcess[str]) -> None:
        self.process = process
        self.stdout = process.stdout
        self.stderr = process.stderr
        self.returncode = process.returncode


@pytest.fixture()
def project_dir(tmp_path: Path) -> Path:
    destination = tmp_path / "project"
    shutil.copytree(
        PROJECT_TEMPLATE,
        destination,
        ignore=shutil.ignore_patterns("dbt_packages", "target", "logs", ".venv"),
    )
    (destination / "packages.yml").write_text(
        f"packages:\n  - local: {ROOT}\n  - package: dbt-labs/dbt_utils\n    version: 1.3.3\n",
        encoding="utf-8",
    )
    return destination


@pytest.fixture()
def profiles_dir(tmp_path: Path) -> Path:
    directory = tmp_path / "profiles"
    directory.mkdir(parents=True, exist_ok=True)
    return directory


def write_duckdb_profile(profiles_dir: Path, target_name: str = "duckdb") -> None:
    profile = f"""
data_test_hooks:
  target: {target_name}
  outputs:
    {target_name}:
      type: duckdb
      path: {profiles_dir / "integration.duckdb"}
      threads: 4
      schema: main
""".strip()
    (profiles_dir / "profiles.yml").write_text(profile + "\n", encoding="utf-8")


def write_snowflake_profile(profiles_dir: Path) -> bool:
    required = [
        "SNOWFLAKE_ACCOUNT",
        "SNOWFLAKE_USER",
        "SNOWFLAKE_PASSWORD",
        "SNOWFLAKE_DATABASE",
        "SNOWFLAKE_WAREHOUSE",
        "SNOWFLAKE_SCHEMA",
    ]
    if any(not os.getenv(key) for key in required):
        return False

    profile = f"""
data_test_hooks:
  target: snowflake
  outputs:
    snowflake:
      type: snowflake
      account: {os.environ["SNOWFLAKE_ACCOUNT"]}
      user: {os.environ["SNOWFLAKE_USER"]}
      password: {os.environ["SNOWFLAKE_PASSWORD"]}
      database: {os.environ["SNOWFLAKE_DATABASE"]}
      warehouse: {os.environ["SNOWFLAKE_WAREHOUSE"]}
      schema: {os.environ["SNOWFLAKE_SCHEMA"]}
      threads: 4
      client_session_keep_alive: false
""".strip()
    (profiles_dir / "profiles.yml").write_text(profile + "\n", encoding="utf-8")
    return True


@pytest.fixture()
def dbt_runner(project_dir: Path, profiles_dir: Path):
    write_duckdb_profile(profiles_dir)

    def run(args: list[str], *, expect_pass: bool = True, env: dict[str, str] | None = None) -> DbtResult:
        merged_env = os.environ.copy()
        if env:
            merged_env.update(env)
        process = subprocess.run(
            ["dbt", *args, "--project-dir", str(project_dir), "--profiles-dir", str(profiles_dir)],
            cwd=ROOT,
            env=merged_env,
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


@pytest.fixture()
def snowflake_dbt_runner(project_dir: Path, profiles_dir: Path):
    if not write_snowflake_profile(profiles_dir):
        pytest.skip("Snowflake credentials are not configured")

    def run(args: list[str], *, expect_pass: bool = True) -> DbtResult:
        process = subprocess.run(
            ["dbt", *args, "--target", "snowflake", "--project-dir", str(project_dir), "--profiles-dir", str(profiles_dir)],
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
