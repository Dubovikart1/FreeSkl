import Foundation
import Testing
@testable import FreeSklCore

@Test func flatParentProfileDecodesNumericIDs() throws {
    let json = Data(#"""
    {
      "school_id": 123,
      "profile_id": 456,
      "person_kind": "PARENT",
      "roles": ["PARENT"],
      "full_name": "Артём Петров",
      "students_for_parent": [
        {
          "profile_id": 789,
          "school_id": 123,
          "full_name": "Иван Петров",
          "class_uuid": "class-1"
        }
      ]
    }
    """#.utf8)

    let me = try makeDecoder().decode(MeDTO.self, from: json)

    #expect(me.schoolId == "123")
    #expect(me.effectivePersonKind == "PARENT")
    #expect(me.effectiveProfileId == "456")
    #expect(me.effectiveFullName == "Артём Петров")
    #expect(me.effectiveRoles == ["PARENT"])
    #expect(me.effectiveChildren.count == 1)
    #expect(me.effectiveChildren.first?.profileId == "789")
    #expect(me.effectiveChildren.first?.name == "Иван Петров")
    #expect(me.effectiveChildren.first?.schoolId == "123")
    #expect(me.effectiveChildren.first?.classUuid == "class-1")
}

@Test func flatStudentProfileDecodesStringIDs() throws {
    let json = Data(#"""
    {
      "school_id": "42",
      "profile_id": "43",
      "person_kind": "STUDENT",
      "full_name": "Мария Петрова",
      "class_uuid": "class-2"
    }
    """#.utf8)

    let me = try makeDecoder().decode(MeDTO.self, from: json)

    #expect(me.schoolId == "42")
    #expect(me.effectivePersonKind == "STUDENT")
    #expect(me.effectiveProfileId == "43")
    #expect(me.effectiveClassUuid == "class-2")
    #expect(me.effectiveChildren.isEmpty)
}

@Test func nestedProfileStillDecodes() throws {
    let json = Data(#"""
    {
      "school_id": "school-1",
      "person": {
        "profile_id": "person-1",
        "role": "PARENT",
        "students_for_parent": [
          {"profile_id": "child-1", "name": "Аня"}
        ]
      }
    }
    """#.utf8)

    let me = try makeDecoder().decode(MeDTO.self, from: json)

    #expect(me.schoolId == "school-1")
    #expect(me.effectivePersonKind == "PARENT")
    #expect(me.effectiveProfileId == "person-1")
    #expect(me.effectiveRoles == ["PARENT"])
    #expect(me.effectiveChildren.first?.name == "Аня")
}

@Test func activeChildSelectionPrefersSavedProfile() {
    let children = [
        ChildDTO(profileId: "a", name: "Аня"),
        ChildDTO(profileId: "b", name: "Боря"),
    ]

    #expect(ChildSelection.resolve(children: children, activeId: "b")?.profileId == "b")
    #expect(ChildSelection.resolve(children: children, activeId: "missing")?.profileId == "a")
    #expect(ChildSelection.resolve(children: [], activeId: "b") == nil)
}
