import corporate_onboarding_poc.docservices;
import corporate_onboarding_poc.plm;
import corporate_onboarding_poc.partyref;
import corporate_onboarding_poc.legalentity;
import corporate_onboarding_poc.creditrating;
import corporate_onboarding_poc.legalcompliance;

function handleOnboarding(OnboardingRequest req) returns OnboardingResponse|error {

    // Step 1: Record Request to Register Party
    plm:PartyRelationshipAdministrativePlan|error registration = registerParty(mapToRegisterParty(req));
    if registration is error {
        return error("Step 1 (Register Party) failed: " + registration.message());
    }
    string partyId = check extractPartyId(registration);

    // Step 2: Analyse and Complete Onboarding Request (eligibility check)
    plm:Qualification|error qualification = retrieveQualification(partyId, qualificationIdFor("EligibilityCheck"));
    if qualification is error {
        return error("Step 2 (Analyse Onboarding Request) failed: " + qualification.message());
    }
    if !isOnboardingRequestEligible(qualification) {
        return error("Step 2 (Analyse Onboarding Request) failed: request is not eligible");
    }

    // Step 3: Verify validity of submitted documents (one BIAN procedure per document)
    if req.documentReferences.length() == 0 {
        return error("Step 3 (Verify Documents) failed: no documents submitted");
    }
    foreach string docRef in req.documentReferences {
        docservices:DocumentServiceProcedure|error verification = verifyDocument(mapToVerifyDocument(partyId, docRef));
        if verification is error {
            return error(string `Step 3 (Verify Documents) failed for ${docRef}: ${verification.message()}`);
        }
        if !isDocumentVerified(verification) {
            return error(string `Step 3 (Verify Documents) failed: document ${docRef} was not verified`);
        }
    }

    // Step 4: Retrieve Corporate Customer Reference Data (related parties)
    RelatedParty[] relatedParties = [];
    foreach partyref:Party_Partyrelationshiptypevalues relType in relatedPartyTypes {
        partyref:Associations|error association = retrieveAssociation(partyId, relType);
        if association is error {
            return error(string `Step 4 (Reference Data) failed for ${relType}: ${association.message()}`);
        }
        RelatedParty? related = toRelatedParty(association, relType);
        if related is RelatedParty {
            relatedParties.push(related);
        }
    }

    // Step 5: Retrieve Corporate Customer Legal Structure (cross-check registration)
    legalentity:LegalEntityDirectoryEntry|error legalEntity = retrieveLegalEntity(legalEntityIdFor(partyId));
    if legalEntity is error {
        return error("Step 5 (Legal Structure) failed: " + legalEntity.message());
    }
    if !matchesRegistration(legalEntity, req.registrationNumber) {
        return error("Step 5 (Legal Structure) failed: registration number does not match the legal entity record");
    }

    // Step 6: Check Related Parties (one PLM Update per related party from Step 4)
    foreach RelatedParty related in relatedParties {
        plm:PartyRelationshipAdministrativePlan|error partyCheck = updatePartyLifecycle(partyId, mapToRelatedPartyCheck(related));
        if partyCheck is error {
            return error(string `Step 6 (Related Parties) failed for ${related.partyReference}: ${partyCheck.message()}`);
        }
        if !isTaskClear(partyCheck) {
            return error(string `Step 6 (Related Parties) failed: related party ${related.partyReference} is not clear`);
        }
    }

    // Step 7: Perform Customer Due Diligence Assessment (CDD, or EDD for Enhanced/High risk)
    DueDiligenceLevel dueDiligenceLevel = dueDiligenceLevelFor(req.riskClassification);
    foreach plm:Assessmenttypevalues assessment in dueDiligenceAssessmentsFor(req.riskClassification) {
        plm:PartyRelationshipAdministrativePlan|error assessmentResult = updatePartyLifecycle(partyId, mapToDueDiligenceAssessment(assessment));
        if assessmentResult is error {
            return error(string `Step 7 (Due Diligence) failed for ${assessment}: ${assessmentResult.message()}`);
        }
        if !isTaskClear(assessmentResult) {
            return error(string `Step 7 (Due Diligence) failed: ${assessment} is not clear`);
        }
    }

    // Step 8: Conduct Credit Process (rating must meet the configured minimum)
    creditrating:CustomerCreditRatingState|error ratingReply = initiateCreditRating(mapToCreditRatingRequest(partyId));
    if ratingReply is error {
        return error("Step 8 (Credit Process) failed: " + ratingReply.message());
    }
    string|error creditRating = extractCreditRating(ratingReply);
    if creditRating is error {
        return error("Step 8 (Credit Process) failed: " + creditRating.message());
    }
    boolean|error meetsMinimum = meetsMinimumCreditRating(creditRating, minimumCreditRating);
    if meetsMinimum is error {
        return error("Step 8 (Credit Process) failed: " + meetsMinimum.message());
    }
    if !meetsMinimum {
        return error(string `Step 8 (Credit Process) failed: credit rating ${creditRating} is not on the scale or is below the minimum ${minimumCreditRating}`);
    }

    // Step 9: Conduct Legal Process (compliance check in the jurisdiction of incorporation)
    legalcompliance:LegalComplianceAssessment|error compliance =
        evaluateLegalCompliance(mapToLegalComplianceCheck(partyId, req.jurisdictionOfIncorporation));
    if compliance is error {
        return error("Step 9 (Legal Process) failed: " + compliance.message());
    }
    if !isLegallyCompliant(compliance) {
        return error("Step 9 (Legal Process) failed: customer is not compliant");
    }

    return {partyReference: partyId, status: "COMPLETED", relatedParties, dueDiligenceLevel, creditRating};
}