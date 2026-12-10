import corporate_onboarding_poc.plm;

function handleOnboarding(OnboardingRequest req) returns OnboardingResponse|error {
    // Step 1: Record Request to Register Party
    plm:PartyRelationshipAdministrativePlan|error registration = registerParty(mapToRegisterParty(req));
    if registration is error {
        return error("Step 1 (Register Party) failed: " + registration.message());
    }
    string partyId = check extractPartyId(registration);

    // Steps 2–9 will go here, using partyId

    return {partyReference: partyId, status: "STEP_1_COMPLETED"};
}