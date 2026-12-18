# BIAN - Corporate Customer Onboarding POC

A reference implementation of the **BIAN v14** business scenario
*Initiate Corporate Customer Onboarding for New Customer*, built as a
**Ballerina** template.

A BIAN workflow describes how several BIAN service domains work together to
complete one banking journey. This repository implements one such workflow end
to end: it calls the official BIAN APIs in the order the scenario defines. It
captures the patterns that BIAN workflows share, so that it can serve as a
template for building other workflows.

When a company asks to become a customer of a bank, the bank runs a defined
onboarding process before accepting it: registering the company, checking its
eligibility, verifying its documents, reviewing who owns and runs it, and
assessing its risk. Each part of this process is handled by a different
business capability of the bank.

This service implements that process as a **workflow**. It receives the
company's onboarding request, coordinates the BIAN services involved in each
step, and passes the results from one step to the next, following the order
defined in the BIAN business scenario. If a step does not pass, the workflow
ends at that step and reports why.

## Contents

-   [How it works](#how-it-works)
-   [The onboarding steps](#the-onboarding-steps)
-   [About BIAN](#about-bian)
-   [Project structure](#project-structure)
-   [Getting started](#getting-started)
-   [Assumptions](#assumptions)
-   [Roadmap](#roadmap)
-   [References](#references)

## How it works

The service sits between the caller (for example, a relationship manager's
application) and the bank's BIAN services. It does not run the checks itself:
it orchestrates them. For each step, it calls the right BIAN service, reads the
result, and moves the onboarding forward to the next step.

<img src="docs/images/bian-onboarding.png" alt="BIAN corporate customer onboarding workflow" width="100%">

Every step follows the same pattern:

1.  **Prepare** the request in the official BIAN format.
1.  **Call** the matching BIAN service.
1.  **Read** the reply and keep any results the next steps need.
1.  **Move on** to the next step, or end the workflow if the step did not pass.

> [!WARNING]
> The workflow currently runs as a **synchronous, fail-fast orchestration**: all steps
> run within one request, and any failure, whether a business rejection or a technical
> error, ends the workflow immediately. Progress is not saved and failed calls are not
> retried. See [Current limitations](#current-limitations).

## The onboarding steps

The steps follow the BIAN business scenario *Initiate Corporate Customer
Onboarding for New Customer*.

| #   | Step                              | BIAN service                   | Status  |
| --- | --------------------------------- | ------------------------------ | ------- |
| 1   | Register the company              | Party Lifecycle Management     | Done    |
| 2   | Check that the request is eligible | Party Lifecycle Management     | Done    |
| 3   | Verify the submitted documents    | Document Services              | Done    |
| 4   | Retrieve related parties          | Party Reference Data Directory | Done |
| 5   | Retrieve the legal structure      | Legal Entity Directory         | Done    |
| 6   | Check related parties             | Party Lifecycle Management     | Done    |
| 7   | Perform customer due diligence    | Party Lifecycle Management     | Done    |
| 8   | Run the credit process            | Customer Credit Rating         | Done    |
| 9   | Run the legal process             | Legal Compliance               | Done    |

### What each built step does

**Step 1: Register the company.** Sends the company's name, legal structure,
and registration number to the bank. The bank opens a record for the company
and returns its reference (for example, `PTY-001`).

*Stops if:* the service is unavailable or no reference is returned.

**Step 2: Check eligibility.** Reads the bank's eligibility check for the
company, for example whether the bank serves this type of company.

*Stops if:* the result is not "Eligible".

**Step 3: Verify documents.** Sends each submitted document to the bank's
document service for verification, one document at a time.

*Stops if:* no documents were submitted, or any document is not "Verified".

**Step 4: Retrieve related parties.** Asks the bank's party reference data for
the parties linked to the company: its parent company and anyone who acts on
its behalf. Each party found is kept and checked in Step 6. Finding none is
fine.

*Stops if:* the service is unavailable.

**Step 5: Retrieve the legal structure.** Reads the company's record in the
bank's legal entity directory and checks that its registration number matches
the one in the request.

*Stops if:* the record is missing or the registration numbers do not match.

**Step 6: Check related parties.** Sends a check to the bank for each related
party found in Step 4 (for example, a parent company). Passes straight through
when the company has no related parties.

*Stops if:* any related party's result is not "Clear".

**Step 7: Perform due diligence.** Runs the KYC, PEP and AML assessments
(Customer Due Diligence). For "Enhanced" or "High" risk companies it also runs
a risk assessment (Enhanced Due Diligence).

*Stops if:* any assessment's result is not "Clear".

**Step 8: Run the credit process.** Asks the bank's credit rating service for
the company's credit rating (for example, `BBB`) and compares it with the
lowest rating the bank accepts (`minimumCreditRating`, default `BB`).

*Stops if:* no rating is returned, the rating is not on the rating scale, or it
is below the minimum.

**Step 9: Run the legal process.** Asks the bank's legal compliance service to
check the company against the laws of its jurisdiction of incorporation. When
this step passes, onboarding is complete.

*Stops if:* the result is not "Compliant".

## About BIAN

[BIAN](https://bian.org) (Banking Industry Architecture Network) is an industry
standard that breaks a bank into small business capabilities and gives each one
a standard API. This project uses **BIAN v14**.

| BIAN term       | Plain meaning                          | Example                               |
| --------------- | -------------------------------------- | ------------------------------------- |
| Service Domain  | A department of the bank               | Party Lifecycle Management            |
| Control Record  | The main record that department keeps  | The company's onboarding record       |
| Behaviour Qualifier | A section inside that record        | Qualification (the check routines)    |
| Action Term     | The standard verb of an operation      | Initiate, Retrieve, Update, Evaluate  |

All BIAN data types and API clients in this project are **generated from the
official BIAN v14 API files**. They are never written by hand, so the code
always matches the standard.

## Project structure

```
.
├── service.bal          # HTTP endpoint that receives onboarding requests
├── workflow.bal         # Runs the steps in order and stops on failure
├── mappings.bal         # Converts between our request and BIAN records
├── functions.bal        # One function per BIAN service call
├── types.bal            # The request and response formats of this service
├── config.bal           # Ports and BIAN service addresses
├── tests/               # Tests for every step, using simulated BIAN replies
├── modules/             # Generated BIAN clients and types (do not edit)
├── specs/               # Official BIAN v14 API files used for generation
└── docs/                # Case study and diagrams
```

## Getting started

### Prerequisites

-   [Ballerina](https://ballerina.io/downloads/) 2201.14.x (Swan Lake Update 14)
-   [Visual Studio Code](https://code.visualstudio.com/) with the Ballerina
    extension (recommended)

### Run the tests

The tests simulate the bank's replies, so no BIAN services are needed.

```shell
bal test
```

To hide warnings from the generated BIAN code:

```shell
bal test 2>&1 | grep -v "undocumented"
```

### Run the service

```shell
bal run
```

The service starts on port `9080`. Send a sample request:

```shell
curl -X POST localhost:9080/api/corporateCustomerOnboarding \
  -H "Content-Type: application/json" \
  -d '{
    "corporateEntityName": "ABC Pvt Ltd",
    "registrationNumber": "PV12345",
    "entityType": "PrivateLimitedCompany",
    "jurisdictionOfIncorporation": "LK",
    "riskClassification": "Standard",
    "documentReferences": ["DOC-001", "DOC-002"]
  }'
```

Note: unless BIAN services are running at the configured addresses, the request
stops at Step 1 with a connection error. This is expected.

A successful response looks like this:

```json
{
  "partyReference": "PTY-001",
  "status": "COMPLETED",
  "relatedParties": [
    {"partyReference": "PTY-900", "relationship": "PartyIsParentOfParty"}
  ],
  "dueDiligenceLevel": "CDD",
  "creditRating": "BBB"
}
```

### Configuration

Default settings can be changed in a `Config.toml` file without changing code.

| Setting               | Default                 | Purpose                                 |
| --------------------- | ----------------------- | --------------------------------------- |
| `servicePort`         | `9080`                  | Port of this service                    |
| `plmUrl`              | `http://localhost:9093` | Party Lifecycle Management service      |
| `docServicesUrl`      | `http://localhost:9095` | Document Services service               |
| `partyRefUrl`         | `http://localhost:9094` | Party Reference Data Directory service  |
| `legalEntityUrl`      | `http://localhost:9093` | Legal Entity Directory service          |
| `creditRatingUrl`     | `http://localhost:9097` | Customer Credit Rating service          |
| `legalComplianceUrl`  | `http://localhost:9098` | Legal Compliance service                |
| `minimumCreditRating` | `BB`                    | Lowest credit rating accepted in Step 8 |

### Regenerate a BIAN client

To regenerate a client from its BIAN API file:

```shell
mkdir -p modules/plm
bal openapi -i specs/PartyLifecycleManagement.yaml --mode client \
  --operations "Initiate","RetrieveQualification","Update" -o modules/plm
```

## Assumptions

BIAN describes *what* each operation means, not *how* a bank implements it.
Some details are left open, so this proof of concept makes the following
assumptions. Each one lives in a single function and can be changed in one
place.

1.  The company's reference after Step 1 is returned in
    `CustomerReference.PartyReference`.
1.  A check routine is identified by its BIAN check type, for example
    `EligibilityCheck`.
1.  Step 2 passes only when the eligibility result is "Eligible".
1.  Step 3 passes only when every document's outcome is "Verified".
1.  Step 3 sends one verification request per document.
1.  Steps 6 and 7 use the Update operation on the company's record,
    because BIAN v14 has no update operation for check routines. The kind of
    check goes in `PartyLife-cycleMaintenanceTaskType` and the bank's answer
    comes back in `PartyLife-cycleMaintenanceTaskResult`.
1.  A Step 6 or Step 7 check passes only when its result is "Clear".
1.  Step 6 sends one check per related party, with task type
    `RelatedPartyCheck` and task `<relationship>:<party reference>`.
1.  Step 7 runs Customer Due Diligence (KYC, PEP and AML assessments) for
    every company, and adds a risk assessment (Enhanced Due Diligence) when
    the risk class is "Enhanced" or "High".
1.  Credit ratings use the scale AAA, AA, A, BBB, BB, B, CCC, CC, C, D (best
    to worst). Step 8 passes only when the rating is on this scale and at or
    above `minimumCreditRating`.
1.  Step 9 passes only when the legal compliance result is "Compliant".

## Current limitations

This is a proof of concept. The workflow is **synchronous, fail-fast and stateless**,
which keeps it simple and easy to test, but has the following limitations.

| Limitation | Effect | Planned improvement |
| --- | --- | --- |
| Any failure ends the workflow | A business rejection and a technical error (network issue, timeout, service down) both stop onboarding at that step | Retry technical errors; end only on business rejections |
| No retries | A short network interruption ends the whole onboarding | Automatic retries with back-off |
| Progress is not saved | If the service stops mid-way, onboarding restarts from Step 1, which can create duplicate records in BIAN services | Durable workflow that resumes from the last completed step |
| No waiting for manual checks | A result such as "Pending" is treated as a failure | Wait for results that need manual review |
| No human approvals | Enhanced Due Diligence cannot pause for senior management approval | Human tasks for approvals |
| Same HTTP status for all failures | Rejections and system errors both return HTTP 500 | Separate responses for rejections and system errors |
| Fixed bank policy | Document requirements and due diligence rules are in code; only the minimum credit rating is configurable | Bank policy in `Config.toml` |
| Document types not checked | Only document references are sent; required document types are not enforced | Typed documents with required types per company type |
| No BIAN services included | Calls fail with a connection error unless BIAN services run at the configured addresses | Demo environment with simulated BIAN services |

> [!NOTE]
> The planned durable version uses
> [`ballerina/workflow`](https://ballerina.io/learn/write-a-workflow-with-ballerina/),
> which saves progress after each step, retries failed calls, waits for manual
> reviews and supports human approval tasks.

## Roadmap

-   [x] Generate BIAN v14 clients for all onboarding services
-   [x] All 9 onboarding steps with tests
-   [ ] Configurable bank policy, for example required documents and
    due diligence levels per risk class
-   [ ] Detailed responses with the results of every step
-   [ ] Waiting for checks that need manual review (durable workflows)
-   [ ] Demo environment with simulated BIAN services
-   [ ] Automate building BIAN workflows like this one

## References

-   [BIAN official API files (v14)](https://github.com/bian-official/public)
-   [BIAN Service Landscape](https://bian.org)
-   [Ballerina documentation](https://ballerina.io/learn/)
-   [Ballerina OpenAPI tool](https://ballerina.io/learn/openapi-tool/)