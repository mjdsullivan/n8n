#!/usr/bin/env python3
import os
import sys
import json
import requests
from datetime import datetime, timedelta
from dotenv import load_dotenv

load_dotenv()

# Fetch usage from last 30 days
ending_at = datetime.now()
starting_at = ending_at - timedelta(days=30)

headers={
        "x-api-key": os.getenv("ANTHROPIC_API_KEY_ADMIN"),
        "anthropic-version": "2023-06-01",
        "content-type": "application/json"
    }
params={
        "starting_at": starting_at.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "ending_at": ending_at.strftime("%Y-%m-%dT%H:%M:%SZ"),
        "bucket_width": "1d"
    }

try:
    # Fetch all pages of cost data
    total_cost = 0.0
    has_more = True
    page_token = None

    while has_more:
        current_params = params.copy()
        if page_token:
            current_params["page"] = page_token

        response = requests.get(
            "https://api.anthropic.com/v1/organizations/cost_report",
            headers=headers,
            params=current_params
        )
        response.raise_for_status()

        data = response.json()

        # Calculate cost from results in each bucket
        if "data" in data and isinstance(data["data"], list):
            for bucket in data["data"]:
                if "results" in bucket and isinstance(bucket["results"], list):
                    for result in bucket["results"]:
                        if "amount" in result:
                            # Amount is in cents as a decimal string
                            total_cost += float(result["amount"])/100.0

        # Check for more pages
        has_more = data.get("has_more", False)
        page_token = data.get("next_page")

        if has_more and not page_token:
            break

    # Threshold
    threshold = 40.0
    exceeds = total_cost > threshold

    # Output structured JSON for n8n
    result = {
        "success": True,
        "total_cost_usd": round(total_cost, 2),
        "threshold_usd": threshold,
        "exceeds_threshold": exceeds,
        "days_checked": 30,
        "start_date": starting_at.strftime("%Y-%m-%d"),
        "end_date": ending_at.strftime("%Y-%m-%d"),
        "message": f"Usage: ${total_cost:.2f} {'EXCEEDS' if exceeds else 'within'} threshold of ${threshold:.2f}"
    }

    print(json.dumps(result))

    # Exit with code 1 if exceeds threshold (optional, for shell script checking)
    sys.exit(1 if exceeds else 0)

except Exception as e:
    error_result = {
        "success": False,
        "error": str(e),
        "total_cost_usd": 0,
        "exceeds_threshold": False
    }
    print(json.dumps(error_result))
    sys.exit(2)
