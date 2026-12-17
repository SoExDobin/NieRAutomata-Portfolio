#pragma once
#include "EngineManager.h"

#include <condition_variable>
#include <deque>
#include <future>
#include <thread>

NS_BEGIN(Engine)

class JobManager final : public EngineManager
{
	NO_COPY(JobManager)
public:
	explicit JobManager() = default;
	~JobManager() override;

public:
	HRESULT Initialize(uint32 workerCount);
	void On_Destroy() override;

	std::future<HRESULT> Submit(std::function<HRESULT()> job);
	HRESULT Parallel_For(uint32 count, const std::function<HRESULT(uint32)>& job);

private:
	void Run_Worker(uint32 workerIndex);
	Bool Push_Task(std::function<void()> task);

private:
	vector<std::thread> m_Workers;
	std::mutex m_QueueMutex;
	std::condition_variable m_QueueCondition;
	std::deque<std::function<void()>> m_Queue;
	Bool m_Stopping = { false };

public:
	static Unique<JobManager> Create(uint32 workerCount = 0);
};

NS_END
