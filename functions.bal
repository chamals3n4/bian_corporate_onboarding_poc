import corporate_onboarding_poc.plm;
import corporate_onboarding_poc.docservices;
import corporate_onboarding_poc.partyref;
import corporate_onboarding_poc.legalentity;
import corporate_onboarding_poc.creditrating;
import corporate_onboarding_poc.legalcompliance;

import ballerina/workflow;

# Step 1: BIAN Party Lifecycle Management - Initiate.
#
# + payload - the party registration request
# + return - the BIAN reply, or an error
@workflow:Activity
function registerParty(plm:PartyRelationshipAdministrativePlan payload)
        returns plm:PartyRelationshipAdministrativePlan|error {
    return plmClient->/PartyLifecycleManagement/Initiate.post(payload);
}

# Step 3: BIAN Document Services - Initiate (document verification).
#
# + payload - the verification procedure for one document
# + return - the BIAN reply, or an error
@workflow:Activity
function verifyDocument(docservices:DocumentServiceProcedure payload)
        returns docservices:DocumentServiceProcedure|error {
    return docServicesClient->/DocumentServices/Initiate.post(payload);
}

# Step 2: BIAN Party Lifecycle Management - Retrieve Qualification.
#
# + partyId - party reference from Step 1
# + qualificationId - which check routine to read
# + return - the qualification record, or an error
@workflow:Activity
function retrieveQualification(string partyId, string qualificationId) returns plm:Qualification|error {
    return plmClient->/PartyLifecycleManagement/[partyId]/Qualification/[qualificationId]/Retrieve();
}

# Step 4: BIAN Party Reference Data Directory - Retrieve Associations.
#
# + partyId - party reference from Step 1
# + associationId - which link to read (its type name)
# + return - the association record, or an error
@workflow:Activity
function retrieveAssociation(string partyId, string associationId) returns partyref:Associations|error {
    return partyRefClient->/PartyReferenceDataDirectory/[partyId]/Associations/[associationId]/Retrieve();
}

# Step 5: BIAN Legal Entity Directory — Retrieve.
#
# + legalEntityId - which legal entity record to read
# + return - the legal entity record, or an error
@workflow:Activity
function retrieveLegalEntity(string legalEntityId) returns legalentity:LegalEntityDirectoryEntry|error {
    return legalEntityClient->/LegalEntityDirectory/[legalEntityId]/Retrieve();
}
# Steps 6 and 7: BIAN Party Lifecycle Management - Update (Control Record).
#
# + partyId - party reference from Step 1
# + payload - the task to record (related party check or due diligence assessment)
# + return - the BIAN reply with the task result, or an error
@workflow:Activity
function updatePartyLifecycle(string partyId, plm:PartyRelationshipAdministrativePlan payload)
        returns plm:PartyRelationshipAdministrativePlan|error {
    return plmClient->/PartyLifecycleManagement/[partyId]/Update.put(payload);
}

# Step 8: BIAN Customer Credit Rating - Initiate.
#
# + payload - the credit rating request
# + return - the BIAN reply with the rating, or an error
@workflow:Activity
function initiateCreditRating(creditrating:CustomerCreditRatingState payload)
        returns creditrating:CustomerCreditRatingState|error {
    return creditRatingClient->/CustomerCreditRating/Initiate.post(payload);
}

# Step 9: BIAN Legal Compliance - Evaluate.
#
# + payload - the legal compliance check
# + return - the BIAN reply with the assessment result, or an error
@workflow:Activity
function evaluateLegalCompliance(legalcompliance:LegalComplianceAssessment payload)
        returns legalcompliance:LegalComplianceAssessment|error {
    return legalComplianceClient->/LegalCompliance/Evaluate.post(payload);
}
