import corporate_onboarding_poc.docservices;
import corporate_onboarding_poc.plm;
import corporate_onboarding_poc.partyref;
import corporate_onboarding_poc.legalentity;
import corporate_onboarding_poc.creditrating;
import corporate_onboarding_poc.legalcompliance;

import ballerina/workflow;

# Bank policy: retry a BIAN service call automatically on a technical error (network issue,
# timeout, service down) before giving up. A business rejection (e.g. "not Eligible") is returned
# directly by the activity and is never retried.
final workflow:AutoRetry & readonly serviceCallRetryPolicy = {
    maxRetries: 3,
    retryDelay: 2.0,
    retryBackoff: 2.0,
    maxRetryDelay: 30.0
};

# The senior management decision on an Enhanced Due Diligence sign-off.
#
# + approved - true if senior management approved continuing the onboarding
public type EddApprovalDecision record {|
    boolean approved;
|};

# Durable version of the corporate customer onboarding workflow.
#
# Each BIAN call runs as a workflow activity: a completed step is never re-run after a crash or
# restart, and the technical-error steps automatically retry instead of failing the whole
# onboarding. Business rejections (not eligible, document not verified, etc.) still stop the
# workflow immediately, same as the synchronous version in workflow.bal.
#
# + ctx - the workflow context, used to call activities and pause for human review
# + req - the onboarding request from the client
# + return - the onboarding result, or an error naming the step and reason it failed
@workflow:Workflow
function onboardCorporateCustomerWorkflow(workflow:Context ctx, OnboardingRequest req)
        returns OnboardingResponse|error {

    // Step 1: Record Request to Register Party
    plm:PartyRelationshipAdministrativePlan registration =
        check ctx->callActivity(registerParty, {payload: mapToRegisterParty(req)},
                retryPolicy = serviceCallRetryPolicy);
    string partyId = check extractPartyId(registration);

    // Step 2: Analyse and Complete Onboarding Request (eligibility check)
    plm:Qualification qualification =
        check ctx->callActivity(retrieveQualification,
                {partyId, qualificationId: qualificationIdFor("EligibilityCheck")},
                retryPolicy = serviceCallRetryPolicy);
    if !isOnboardingRequestEligible(qualification) {
        return error("Step 2 (Analyse Onboarding Request) failed: request is not eligible");
    }

    // Step 3: Verify validity of submitted documents (one BIAN procedure per document)
    if req.documentReferences.length() == 0 {
        return error("Step 3 (Verify Documents) failed: no documents submitted");
    }
    foreach string docRef in req.documentReferences {
        docservices:DocumentServiceProcedure verification =
            check ctx->callActivity(verifyDocument, {payload: mapToVerifyDocument(partyId, docRef)},
                    retryPolicy = serviceCallRetryPolicy);
        if !isDocumentVerified(verification) {
            return error(string `Step 3 (Verify Documents) failed: document ${docRef} was not verified`);
        }
    }

    // Step 4: Retrieve Corporate Customer Reference Data (related parties)
    RelatedParty[] relatedParties = [];
    foreach partyref:Party_Partyrelationshiptypevalues relType in relatedPartyTypes {
        partyref:Associations association =
            check ctx->callActivity(retrieveAssociation, {partyId, associationId: relType},
                    retryPolicy = serviceCallRetryPolicy);
        RelatedParty? related = toRelatedParty(association, relType);
        if related is RelatedParty {
            relatedParties.push(related);
        }
    }

    // Step 5: Retrieve Corporate Customer Legal Structure (cross-check registration)
    legalentity:LegalEntityDirectoryEntry legalEntity =
        check ctx->callActivity(retrieveLegalEntity, {legalEntityId: legalEntityIdFor(partyId)},
                retryPolicy = serviceCallRetryPolicy);
    if !matchesRegistration(legalEntity, req.registrationNumber) {
        return error("Step 5 (Legal Structure) failed: registration number does not match the legal entity record");
    }

    // Step 6: Check Related Parties (one PLM Update per related party from Step 4)
    foreach RelatedParty related in relatedParties {
        plm:PartyRelationshipAdministrativePlan partyCheck =
            check ctx->callActivity(updatePartyLifecycle, {partyId, payload: mapToRelatedPartyCheck(related)},
                    retryPolicy = serviceCallRetryPolicy);
        if !isTaskClear(partyCheck) {
            return error(string `Step 6 (Related Parties) failed: related party ${related.partyReference} is not clear`);
        }
    }

    // Step 7: Perform Customer Due Diligence Assessment (CDD, or EDD for Enhanced/High risk)
    DueDiligenceLevel dueDiligenceLevel = dueDiligenceLevelFor(req.riskClassification);
    foreach plm:Assessmenttypevalues assessment in dueDiligenceAssessmentsFor(req.riskClassification) {
        plm:PartyRelationshipAdministrativePlan assessmentResult =
            check ctx->callActivity(updatePartyLifecycle, {partyId, payload: mapToDueDiligenceAssessment(assessment)},
                    retryPolicy = serviceCallRetryPolicy);
        if !isTaskClear(assessmentResult) {
            return error(string `Step 7 (Due Diligence) failed: ${assessment} is not clear`);
        }
    }

    // Step 7b: Enhanced Due Diligence needs senior management sign-off before continuing.
    if dueDiligenceLevel == "EDD" {
        EddApprovalDecision|workflow:HumanTaskError decision =
            ctx->awaitHumanTask("eddSignOff", taskInput = {partyReference: partyId, riskClassification: req.riskClassification},
                    userRoles = "senior-management",
                    title = "Enhanced Due Diligence sign-off",
                    description = string `Approve or reject onboarding for party ${partyId} (risk: ${req.riskClassification})`,
                    timeout = {hours: 72});
        if decision is workflow:HumanTaskTimeoutError {
            return error(string `Step 7b (EDD Sign-off) failed: no decision within 72 hours for party ${partyId} (timed out at ${decision.detail().timedOutAt})`);
        }
        if decision is error {
            return error("Step 7b (EDD Sign-off) failed: " + decision.message());
        }
        if !decision.approved {
            return error(string `Step 7b (EDD Sign-off) failed: senior management rejected onboarding for party ${partyId}`);
        }
    }

    // Step 8: Conduct Credit Process (rating must meet the configured minimum)
    creditrating:CustomerCreditRatingState ratingReply =
        check ctx->callActivity(initiateCreditRating, {payload: mapToCreditRatingRequest(partyId)},
                retryPolicy = serviceCallRetryPolicy);
    string creditRating = check extractCreditRating(ratingReply);
    boolean meetsMinimum = check meetsMinimumCreditRating(creditRating, minimumCreditRating);
    if !meetsMinimum {
        return error(string `Step 8 (Credit Process) failed: credit rating ${creditRating} is not on the scale or is below the minimum ${minimumCreditRating}`);
    }

    // Step 9: Conduct Legal Process (compliance check in the jurisdiction of incorporation)
    legalcompliance:LegalComplianceAssessment compliance =
        check ctx->callActivity(evaluateLegalCompliance,
                {payload: mapToLegalComplianceCheck(partyId, req.jurisdictionOfIncorporation)},
                retryPolicy = serviceCallRetryPolicy);
    if !isLegallyCompliant(compliance) {
        return error("Step 9 (Legal Process) failed: customer is not compliant");
    }

    return {partyReference: partyId, status: "COMPLETED", relatedParties, dueDiligenceLevel, creditRating};
}
