import corporate_onboarding_poc.docservices;
import corporate_onboarding_poc.plm;
import corporate_onboarding_poc.partyref;
import corporate_onboarding_poc.legalentity;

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

    // Steps 6–9 will go here

    return {partyReference: partyId, status: "STEP_5_COMPLETED", relatedParties};
}