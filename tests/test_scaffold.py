from pathlib import Path


def test_package_scaffold_exists():
    root = Path(__file__).resolve().parents[1]
    assert (root / "dbt_project.yml").exists()
    assert (root / "integration_tests" / "project" / "dbt_project.yml").exists()
