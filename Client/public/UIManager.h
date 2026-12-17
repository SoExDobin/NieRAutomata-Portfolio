#pragma once
#include "Client_Define.h"
#include "Engine_Define.h"
#include <array>
#include <deque>

NS_BEGIN(Engine)
class GameObject;
NS_END

NS_BEGIN(Client)
class CommunicationUI;

struct CommunicationLine
{
    wstring speaker;
    wstring text;
    wstring voiceTag;
    Float holdSeconds{ 4.f };
    Bool showPodUI{ true };
    Bool soundOnly{};
};

struct CommunicationDesc
{
    Weak<GameObject> pod;
    wstring portraitTag; // Optional baked portrait texture; empty uses SOUND ONLY.
    vector<CommunicationLine> lines;
};

enum class COMMUNICATION_CUE { CITY_BRIEFING, EM8000_ENCOUNTER, EM8000_RAGE, AFTER_EM8000, CITY_HANDOVER,
    PARK_BRIEFING, PARK_ENTRANCE, RABBIT_LOOK, RABBIT_ENCOUNTER, RABBIT_TAUNT, RABBIT_SULK, AFTER_RABBIT, PARK_BRIDGE,
    EM3000_ENCOUNTER, EM3000_COMBAT, EM3000_BULLET, EM3000_GROGGY, EM3000_RAGE, EM3000_PUPPETS, EM3000_CRITICAL,
    AFTER_EM3000, END };

class CLIENT_DLL UIManager final
{
public:
    UIManager() = default;
    ~UIManager();
    Bool Play_Communication(const CommunicationDesc& desc);
    void Cancel_Communication();
    Bool Is_CommunicationPlaying() const;
    void Queue_Scenario(COMMUNICATION_CUE cue);
    // The cue has been queued (or superseded) during this level visit; spawners wait on it.
    Bool Is_ScenarioQueued(COMMUNICATION_CUE cue) const { return cue < COMMUNICATION_CUE::END && m_Queued[static_cast<size_t>(cue)]; }
    void Update(LEVEL level, Float timeDelta, Bool entryReady);
    void End_Level(LEVEL level);
    HRESULT Ready_Resources();

private:
    enum class State { IDLE, CALLING, OPENING, LINE, GAP, CLOSING };
    Shared<GameObject> Find_Pod() const;
    void Begin_Line();
    void Start_Line();
    void Enter_State(State state);
    void Play_Signal(const tChar* tag);
    Bool Is_Remote(const CommunicationLine& line) const { return line.showPodUI && !m_Current.portraitTag.empty() && !line.soundOnly; }
    void Finish_Communication();

    LEVEL m_Level{ LEVEL::LEVEL_END };
    Bool m_ResourcesReady{};
    Bool m_ResourcesFailed{};
    std::array<CommunicationDesc, ETOI(COMMUNICATION_CUE::END)> m_Scenarios{};
    std::array<Bool, ETOI(COMMUNICATION_CUE::END)> m_Queued{};
    std::deque<COMMUNICATION_CUE> m_Pending;
    Float m_ScenarioDelay{};
    CommunicationDesc m_Current;
    COMMUNICATION_CUE m_CurrentCue{ COMMUNICATION_CUE::END };
    Weak<CommunicationUI> m_View;
    size_t m_LineIndex{};
    State m_State{ State::IDLE };
    Float m_Elapsed{};
    Bool m_HasVoice{};
};
NS_END
