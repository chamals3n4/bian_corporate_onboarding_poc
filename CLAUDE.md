# CLAUDE.md

Guidance for Claude when working in this repository.

## What this project is

A proof of concept (POC) that automates **BIAN business workflows** in **Ballerina**, built as a Choreo Labs internship project.

The first use case is **Corporate Customer Onboarding**, the BIAN business scenario "Initiate Corporate Customer Onboarding for New Customer". It is a workflow service that calls 9 BIAN service operations in a fixed order.

Later scope (do not build yet unless asked): about 3 corporate and 3 retail banking workflows, followed by an AI part.

## Current status

**Research and design are done. No code has been written yet.**
Do not assume any file, module or test exists. Check before you reference it.

## Read these first

- The case study in `docs/` explains the business domain: BIAN terms (Service Domain, Control Record, Behavior Qualifier, Action Term), corporate onboarding, UBOs and the 25% threshold, CDD vs EDD, the 9 steps, and open questions. **It is the source of truth for domain meaning.** Read it before you change workflow logic.
- The sequence diagram for the 9 steps is in `docs/images/`.

## Standards and sources of truth

- **BIAN version: v14.0.0 only.** Do not use v12 or v13 specs or names.
- **API contracts:** the official BIAN v14 OpenAPI files from `github.com/bian-official/public`, folder `release14.0.0/semantic-apis/oas3 /yamls` (the folder name has a trailing space after `oas3`). Keep local copies in `specs/`.
- **Never hand-write BIAN types or clients.** Generate them from `specs/` with `bal openapi`. If a generated type looks wrong, fix the generation (options, operations filter), not the generated file.
- **Reference repo (reference only, do not copy code):** `github.com/ballerina-platform/module-ballerinax-financial.bian`. Its `workflows/modules/corporate_customer_onboarding` shows the intended step order, but it is incomplete and has known problems (see "Known issues in the reference repo").

## The 9 steps and their v14 endpoints

| # | Step | Service Domain | v14 endpoint (operationId) | Spec file |
|---|---|---|---|---|
| 1 | Record Request to Register Party | Party Lifecycle Management | `POST /PartyLifecycleManagement/Initiate` (Initiate) | PartyLifecycleManagement.yaml |
| 2 | Analyse and Complete Onboarding Request | Party Lifecycle Management | `GET /PartyLifecycleManagement/{id}/Qualification/{id}/Retrieve` (RetrieveQualification) | PartyLifecycleManagement.yaml |
| 3 | Verify validity of submitted documents | Document Services | `POST /DocumentServices/Initiate` (Initiate) | DocumentServices.yaml |
| 4 | Retrieve Corporate Customer Reference Data | Party Reference Data Directory | `GET /PartyReferenceDataDirectory/{id}/Associations/{id}/Retrieve` (RetrieveAssociations) | PartyReferenceDataDirectory.yaml |
| 5 | Retrieve Corporate Customer Legal Structure | Legal Entity Directory | `GET /LegalEntityDirectory/{id}/Retrieve` (Retrieve) | LegalEntityDirectory.yaml |
| 6 | Check Related Parties | Party Lifecycle Management | **Open question**, candidate `PUT /PartyLifecycleManagement/{id}/Update` or `/Execute` | PartyLifecycleManagement.yaml |
| 7 | Perform Customer Due Diligence Assessment | Party Lifecycle Management | **Open question**, same candidates as step 6 | PartyLifecycleManagement.yaml |
| 8 | Conduct Credit Process | Customer Credit Rating | `POST /CustomerCreditRating/Initiate` (Initiate) | CustomerCreditRating.yaml |
| 9 | Conduct Legal Process | Legal Compliance | `POST /LegalCompliance/Evaluate` (Evaluate) | LegalCompliance.yaml |

Alternatives seen in the reference repo: DocumentDirectory `Register` for step 3 and RegulatoryCompliance `Evaluate` for step 9. Do not switch to these without asking.

## Planned architecture

One Ballerina package, with a workflow layer that calls BIAN service domains through generated clients.

```
onboarding_poc/
├── Ballerina.toml
├── Config.toml          ← policy + URLs (see "Configurable policy")
├── specs/               ← BIAN v14 yaml files (input only)
├── modules/             ← GENERATED clients + types, one module per service domain
│   ├── plm/  docservices/  partyref/  legalentity/  creditrating/  legalcompliance/
├── types.bal            ← our own API request/response types (hand-written)
├── config.bal           ← configurable values + client instances
├── mappings.bal         ← our request / earlier step results → BIAN records
├── functions.bal        ← one small function per BIAN call
├── workflow.bal         ← the 9 steps in order
├── service.bal          ← POST /api/corporateCustomerOnboarding
└── tests/
```

Generate a client per service domain, limited to the operations used:

```bash
bal openapi -i specs/PartyLifecycleManagement.yaml --mode client --operations "Initiate","RetrieveQualification","Update" -o modules/plm
```

## Coding rules

- **Ballerina Swan Lake 2201.13.x.**
- **One pattern per step:** a mapping function, then a call function, then a line in the workflow, then a test. Keep steps in BIAN order.
- **Fail fast:** use `check`, so any failed step stops the workflow and returns an error that names the step.
- **Pass real data between steps.** Never hard-code IDs (the reference repo uses `"1234"`).
- **Use only allowed BIAN enum values** from the v14 spec (for example `PartyType: "Organisation"`, `PartyIdentificationType: "Registrationauthorityidentification"`).
- **Do not edit files under `modules/`.** They are generated.
- **Do not reorder the 9 steps**, and do not let config reorder them.
- **Keep business decisions out of code where possible** (see next section).
- Write file names and identifiers in English, sentence case for docs, and Ballerina naming conventions for code.

## Configurable policy (design, not built yet)

Bank policy must be configurable, not hard-coded:

1. **Values in `Config.toml`** via typed `configurable` records, checked at startup. Examples: risk classification → due diligence level (Standard/Enhanced/High → Simplified/Enhanced/Full EDD), required documents per entity type, UBO ownership threshold (default 25%), minimum credit rating and what to do below it (REJECT/ESCALATE/CONTINUE), switches for optional steps.
2. **Code hooks** for rules that config cannot express (for example indirect ownership chains, PEP or high-risk country escalation). Provide default implementations.
3. **Fixed step order.** Optional steps can be switched off, not reordered.

DX rules: works with zero config (sensible defaults), fails at startup with a clear message on bad config, and logs every decision with the rule that caused it (for example "Step 7: EnhancedDueDiligence because riskClassification = Enhanced").

## Testing

- **No mock backend server.** Test the workflow with Ballerina's `@test:Mock` to replace the step call functions (for example `registerParty`) with fake responses.
- Each step needs a success test and a failure test (the workflow must stop and report the failing step).
- How to demo against live endpoints is an open question.

## Commands

```bash
bal build     # compile
bal test      # run tests
bal run       # start the service (port from Config.toml, default 9080)
```
## POC assumptions (BIAN v14 leaves these to the implementation)

BIAN semantic APIs are implementation agnostic: v12, v13 and v14 define no ID field in
Initiate replies, and v14 has only Retrieve on the Qualification BQ. For the POC we assume
the following. Each assumption lives in one function so it can be changed in one place.

1. Party ID = `CustomerReference.PartyReference` from the PLM Initiate reply (`extractPartyId`).
2. Qualification ID = the QualificationType value, e.g. `KYCAssessment` (`qualificationIdFor`).
3. Steps 6 and 7 use `PUT /PartyLifecycleManagement/{id}/Update` on the Control Record,
   because v14 has no Update on Qualification (`updatePartyLifecycle`). The check kind goes in
   `PartyLife-cycleMaintenanceTaskType`; the outcome comes back in `PartyLife-cycleMaintenanceTaskResult`.
   Step 6 sends one `RelatedPartyCheck` per related party from Step 4 (`mapToRelatedPartyCheck`).
4. A document passes Step 3 only if `DocumentServiceOutcome` is "Verified" (`isDocumentVerified`).
5. Step 3 runs one DocumentServices procedure per submitted document.
6. A Step 6 or 7 task passes only if its TaskResult is "Clear", case-insensitive (`isTaskClear`).
7. Step 7: CDD = KYCAssessment + PEPAssessment + AMLAssessment; EDD adds RiskAssessment and applies
   when riskClassification is "Enhanced" or "High" (`dueDiligenceAssessmentsFor`, `dueDiligenceLevelFor`).

Do not change these without updating this section. Confirm each with the mentor.

## Open questions (confirm with mentor before deciding)

1. **Steps 6 and 7 endpoints.** v14 has only `RetrieveQualification` on the Qualification BQ, with no Update or Execute.
2. **Party ID after step 1.** The v14 `PartyRelationshipAdministrativePlan` response has no ID field. The working assumption is to use `CustomerReference.PartyReference`.
3. **Scope.** Does the POC stop after step 9, or continue to agreement and account opening?
4. **Demo environment.** What should the POC call when demoed live?
5. **KYC/AML/PEP.** v14 has no separate KYC service domain. These are assessment types inside Party Lifecycle Management. Decide how steps 6 and 7 represent them.

## Known issues in the reference repo (do not repeat)

- Workflow mappers are empty and IDs are hard-coded to `"1234"`.
- Service resources accept POST but call the backend with GET and drop the payload.
- Steps 6 and 7 call a Qualification Update endpoint that does not exist in v14.
- Its README sets `PartyRelationshipType` to `"CorporateCustomer"`, which is not a valid v14 value.
- There is no backend in the repo, and `agents.bal` is empty.

## Keeping this file current

Update this file when an open question is decided, when the layout or commands change, or when a new workflow is added. Move decided items out of "Open questions" and into the relevant section.