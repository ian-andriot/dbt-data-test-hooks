from pathlib import Path


def test_package_scaffold_exists():
    root = Path(__file__).resolve().parents[2]
    assert (root / "dbt_project.yml").exists()
    assert (root / "tests" / "fixtures" / "project" / "dbt_project.yml").exists()
