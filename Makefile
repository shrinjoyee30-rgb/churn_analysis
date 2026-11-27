.PHONY: install all generate analyse notebook test serve clean

install:
	pip install -r requirements.txt

all:
	python -m churn all

generate:
	python -m churn generate

analyse:
	python -m churn analyse

notebook:
	python notebooks/build_notebook.py

test:
	pytest -q

serve:
	python -m http.server 8000 -d dashboard

clean:
	rm -f data/churn.duckdb data/exports/dashboard.json
	rm -rf .pytest_cache **/__pycache__
